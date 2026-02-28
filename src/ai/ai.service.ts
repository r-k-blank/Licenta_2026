import { Injectable, Inject } from '@nestjs/common';
import { CACHE_MANAGER } from '@nestjs/cache-manager';
import { Cache } from 'cache-manager';
import { PrismaService } from '../prisma/prisma.service';
import { PlacesService } from '../places/places.service';
import * as crypto from 'crypto';

interface Message {
  role: 'user' | 'assistant' | 'system';
  content: string;
}

interface OllamaResponse {
  model: string;
  created_at: string;
  message: {
    role: string;
    content: string;
  };
  done: boolean;
}

@Injectable()
export class AiService {
  constructor(
    private prisma: PrismaService,
    private placesService: PlacesService,
    @Inject(CACHE_MANAGER) private cacheManager: Cache,
  ) {}
  
  private readonly ollamaUrl = 'http://localhost:11434';
  private readonly model = 'llama3'; // Updated to Llama3

  private readonly systemPrompt = `Ești un asistent de călătorie expert pentru aplicația ATLAS (Moldova).

REGULI CRITICE:
1. Răspunzi în limba utilizatorului.
2. NU INVENTA coordonate sau locații! Folosește DOAR locațiile din CONTEXT.
3. Dacă o locație nu e în CONTEXT, nu o include în itinerariu.
4. NU pune coordonate în răspuns - doar numele locației.

CÂND CREEZI UN ITINERARIU, FOLOSEȘTE ACEST FORMAT:

📅 **Ziua 1: [Titlu scurt]**

🕐 09:00 - [Numele activității]
📍 [Numele EXACT al locației din CONTEXT]
💡 [Un sfat scurt]

🕐 12:00 - [Următoarea activitate]
📍 [Locație din CONTEXT]

IMPORTANT:
- Folosește DOAR locații care apar în secțiunea CONTEXT!
- NU inventa nume de restaurante, hoteluri sau locuri!
- Dacă nu găsești suficiente locații, menționează generic "un restaurant din zonă"
- Maximum 4-5 activități pe zi`;

  /**
   * Trimite un mesaj către Ollama și primește răspunsul
   */
  async chat(userMessage: string, conversationHistory: Message[] = []): Promise<string> {
    // 1. Verificăm cache-ul (Redis)
    const cacheKey = `ai_response:${crypto.createHash('md5').update(userMessage).digest('hex')}`;
    const cachedResponse = await this.cacheManager.get<string>(cacheKey);
    
    if (cachedResponse) {
      console.log('🚀 [AI] Cache hit for:', userMessage.substring(0, 50));
      return cachedResponse;
    }

    // 2. Construim contextul RAG (Retrieval-Augmented Generation)
    const context = await this.retrieveContext(userMessage);
    
    // 3. Pregătim mesajele
    const finalSystemPrompt = `${this.systemPrompt}\n\nCONTEXT RELEVANT DIN BAZA DE DATE:\n${context}`;
    
    const messages: Message[] = [
      { role: 'system', content: finalSystemPrompt },
      ...conversationHistory,
      { role: 'user', content: userMessage },
    ];

    try {
      console.log(`🤖 [AI] Sending to Ollama (${this.model})...`);
      const response = await fetch(`${this.ollamaUrl}/api/chat`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          model: this.model,
          messages,
          stream: false,
          options: {
            temperature: 0.7, // Mai creativ
            num_ctx: 4096,    // Context mai mare
          }
        }),
      });

      if (!response.ok) {
        throw new Error(`Ollama error: ${response.status} ${response.statusText}`);
      }

      const data: OllamaResponse = await response.json();
      const aiResponse = data.message.content;

      // 4. Salvăm în cache (1 oră)
      await this.cacheManager.set(cacheKey, aiResponse, 3600000);

      return aiResponse;
    } catch (error) {
      console.error('❌ [AI] Ollama error:', error);
      if (error instanceof Error && error.message.includes('fetch')) {
        throw new Error('Serviciul AI nu este disponibil. Asigură-te că Ollama rulează și are modelul llama3 instalat.');
      }
      throw error;
    }
  }

  /**
   * Caută informații relevante în baza de date (RAG)
   * Oferă AI-ului o listă de locații REALE pentru a alege
   */
  private async retrieveContext(query: string): Promise<string> {
    try {
      const cleanQuery = query.replace(/[^\w\săâîșț]/gi, ' ').trim().toLowerCase();
      
      // Detectăm dacă e o cerere de itinerariu pentru un oraș
      const isChisinau = cleanQuery.includes('chișinău') || cleanQuery.includes('chisinau') || cleanQuery.includes('moldova');
      
      let allPlaces: any[] = [];
      
      if (isChisinau) {
        // Pentru Chișinău, oferim o selecție variată de locuri REALE
        const categories = [
          { query: 'museum', type: 'muzee' },
          { query: 'park', type: 'parcuri' },
          { query: 'restaurant', type: 'restaurante' },
          { query: 'cafe', type: 'cafenele' },
          { query: 'church', type: 'biserici' },
          { query: 'hotel', type: 'hoteluri' },
          { query: 'theatre', type: 'teatre' },
        ];
        
        for (const cat of categories) {
          const places = await this.placesService.searchNearby(47.022, 28.835, 5000, cat.query);
          allPlaces.push(...places.items.slice(0, 5)); // Top 5 din fiecare categorie
        }
        
        // Adăugăm și căutare generală
        const general = await this.placesService.searchNearbyExtended(47.022, 28.835, 3000, '');
        allPlaces.push(...general.items.slice(0, 10));
      } else {
        // Căutare specifică
        const specificPlaces = await this.placesService.searchByName(cleanQuery, 10);
        allPlaces.push(...specificPlaces);
      }
      
      // Deduplicare și filtrare
      const uniquePlaces = allPlaces
        .filter((place, index, self) => 
          index === self.findIndex((p) => p.name === place.name) && place.name
        )
        .slice(0, 30);

      if (uniquePlaces.length === 0) {
        return "Nu am găsit locuri în baza de date. Folosește nume generice de locuri.";
      }

      console.log(`📍 [RAG] Found ${uniquePlaces.length} real places for context`);
      
      return `LOCAȚII REALE DIN BAZA DE DATE (folosește DOAR aceste nume):\n` + 
        uniquePlaces.map(p => `• ${p.name} (${p.type})`).join('\n');

    } catch (e) {
      console.error('⚠️ [AI] RAG Error:', e);
      return "";
    }
  }

  /**
   * Generează un itinerariu complet bazat pe parametri
   */
  async generateItinerary(params: {
    destination: string;
    days: string;
    interests?: string;
    budget?: string;
    travelStyle?: string;
  }): Promise<string> {
    const { destination, days, interests, budget, travelStyle } = params;

    let prompt = `Creează un itinerariu detaliat pentru ${days} zile în ${destination}.`;

    if (interests) {
      prompt += ` Interese: ${interests}.`;
    }
    if (budget) {
      prompt += ` Buget: ${budget}.`;
    }
    if (travelStyle) {
      prompt += ` Stil de călătorie: ${travelStyle}.`;
    }

    prompt += `\n\nInclude pentru fiecare zi:
- Activități cu ore specifice
- Locații exacte (nume de locuri)
- Recomandări pentru mese
- Sfaturi practice
- Estimare costuri unde e posibil`;

    return this.chat(prompt);
  }

  /**
   * Verifică dacă Ollama este disponibil
   */
  async checkHealth(): Promise<{ available: boolean; model: string }> {
    try {
      const response = await fetch(`${this.ollamaUrl}/api/tags`);
      
      if (!response.ok) {
        return { available: false, model: this.model };
      }

      const data = await response.json();
      const models = data.models || [];
      const hasModel = models.some((m: { name: string }) => m.name.includes(this.model));

      return { available: true, model: hasModel ? this.model : 'not installed' };
    } catch {
      return { available: false, model: this.model };
    }
  }

  // ========== CONVERSATION MANAGEMENT ==========

  /**
   * Creează o conversație nouă
   */
  async createConversation(userId: string, title?: string) {
    return this.prisma.aiConversation.create({
      data: {
        userId,
        title: title || 'New Conversation',
      },
      include: { messages: true },
    });
  }

  /**
   * Obține toate conversațiile unui user
   */
  async getConversations(userId: string) {
    return this.prisma.aiConversation.findMany({
      where: { userId },
      orderBy: { updatedAt: 'desc' },
      include: {
        messages: {
          orderBy: { createdAt: 'asc' },
          take: 1, // Doar primul mesaj pentru preview
        },
      },
    });
  }

  /**
   * Obține o conversație cu toate mesajele
   */
  async getConversation(conversationId: string, userId: string) {
    return this.prisma.aiConversation.findFirst({
      where: { id: conversationId, userId },
      include: {
        messages: {
          orderBy: { createdAt: 'asc' },
        },
      },
    });
  }

  /**
   * Trimite mesaj și salvează în conversație
   */
  async sendMessageToConversation(
    conversationId: string,
    userId: string,
    userMessage: string,
  ) {
    // Verificăm că conversația aparține userului
    const conversation = await this.prisma.aiConversation.findFirst({
      where: { id: conversationId, userId },
      include: { messages: { orderBy: { createdAt: 'asc' } } },
    });

    if (!conversation) {
      throw new Error('Conversation not found');
    }

    // Salvăm mesajul userului
    await this.prisma.aiMessage.create({
      data: {
        role: 'user',
        content: userMessage,
        conversationId,
      },
    });

    // Construim istoricul pentru AI
    const history: Message[] = conversation.messages.map((m) => ({
      role: m.role as 'user' | 'assistant',
      content: m.content,
    }));

    // Obținem răspunsul AI
    const aiResponse = await this.chat(userMessage, history);

    // Salvăm răspunsul AI
    await this.prisma.aiMessage.create({
      data: {
        role: 'assistant',
        content: aiResponse,
        conversationId,
      },
    });

    // Actualizăm titlul conversației dacă e prima interacțiune
    if (conversation.messages.length === 0) {
      const title = this.generateConversationTitle(userMessage);
      await this.prisma.aiConversation.update({
        where: { id: conversationId },
        data: { title },
      });
    }

    // Actualizăm updatedAt
    await this.prisma.aiConversation.update({
      where: { id: conversationId },
      data: { updatedAt: new Date() },
    });

    return {
      message: aiResponse,
      conversationId,
    };
  }

  /**
   * Șterge o conversație
   */
  async deleteConversation(conversationId: string, userId: string) {
    const conversation = await this.prisma.aiConversation.findFirst({
      where: { id: conversationId, userId },
    });

    if (!conversation) {
      throw new Error('Conversation not found');
    }

    await this.prisma.aiConversation.delete({
      where: { id: conversationId },
    });

    return { success: true };
  }

  // ========== TRIP CREATION FROM AI ==========

  /**
   * Creează un trip din conversația AI
   */
  async createTripFromConversation(
    conversationId: string,
    userId: string,
    tripData: {
      title: string;
      startDate: Date;
      budget?: number;
    },
  ) {
    // Verificăm conversația
    const conversation = await this.prisma.aiConversation.findFirst({
      where: { id: conversationId, userId },
      include: { messages: { orderBy: { createdAt: 'asc' } } },
    });

    if (!conversation) {
      throw new Error('Conversation not found');
    }

    // Găsim ultimul mesaj al AI care conține itinerariul
    const lastAiMessage = [...conversation.messages]
      .reverse()
      .find((m) => m.role === 'assistant');

    // Creăm trip-ul
    const trip = await this.prisma.trip.create({
      data: {
        title: tripData.title,
        startDate: tripData.startDate,
        budget: tripData.budget || 0,
        userId,
        imageUrl: `https://picsum.photos/seed/${Date.now()}/500/300`,
      },
    });

    // Parsăm activitățile din mesajul AI (dacă există)
    if (lastAiMessage) {
      console.log(`🔍 [AI] Parsing activities from AI response (${lastAiMessage.content.length} chars)`);
      console.log(`📝 [AI] Response preview: ${lastAiMessage.content.substring(0, 300)}...`);
      
      const activities = this.parseActivitiesFromText(lastAiMessage.content, tripData.startDate);
      console.log(`📋 [AI] Parsed ${activities.length} activities`);
      
      for (const activity of activities) {
        console.log(`  - Activity: "${activity.title}", Location: "${activity.location || 'none'}"`);
        
        // Încercăm să găsim coordonatele pentru locație
        let latitude = 0;
        let longitude = 0;
        
        // Strategii multiple de geocoding
        const searchTerms = this.generateSearchTerms(activity.title, activity.location);
        
        for (const term of searchTerms) {
          if (latitude !== 0) break; // Am găsit deja
          
          try {
            const coords = await this.placesService.geocode(term);
            if (coords) {
              latitude = coords.latitude;
              longitude = coords.longitude;
              console.log(`📍 [AI] Geocoded "${term}" -> ${latitude}, ${longitude}`);
            }
          } catch (e) {
            // Continuăm cu următorul termen
          }
        }
        
        // Fallback: dacă nu am găsit, folosim centrul Chișinăului
        if (latitude === 0) {
          console.log(`⚠️ [AI] No results, using Chișinău center as fallback`);
          latitude = 47.0245 + (Math.random() - 0.5) * 0.01; // Ușor randomizat
          longitude = 28.8322 + (Math.random() - 0.5) * 0.01;
        }

        await this.prisma.activity.create({
          data: {
            title: activity.title,
            description: activity.description || activity.location || '',
            time: activity.time,
            type: 'other',
            latitude,
            longitude,
            tripId: trip.id,
          },
        });
      }
    } else {
      console.log(`⚠️ [AI] No AI message found to parse activities from`);
    }

    // Legăm conversația de trip
    await this.prisma.aiConversation.update({
      where: { id: conversationId },
      data: { generatedTripId: trip.id },
    });

    return this.prisma.trip.findUnique({
      where: { id: trip.id },
      include: { activities: true },
    });
  }

  /**
   * Parsează activitățile din textul generat de AI
   * Suportă multiple formate de itinerariu
   */
  private parseActivitiesFromText(text: string, startDate: Date): { title: string; description?: string; time: Date; location?: string }[] {
    const activities: { title: string; description?: string; time: Date; location?: string }[] = [];
    
    let currentDay = 0;
    let currentActivity: { title: string; time: Date; location?: string; description?: string } | null = null;
    let defaultHour = 9; // Ora default dacă nu e specificată
    
    const lines = text.split('\n');
    
    for (let i = 0; i < lines.length; i++) {
      const line = lines[i].trim();
      if (!line) continue;
      
      // Detectăm ziua - multiple formate
      // "📅 **Ziua 1**", "Ziua 1:", "Day 1:", "**Ziua 1**"
      const dayMatch = line.match(/(?:📅\s*)?(?:\*\*)?(?:Ziua|Day)\s*(\d+)(?:\*\*)?[:\s-]*/i);
      if (dayMatch) {
        currentDay = parseInt(dayMatch[1]) - 1;
        defaultHour = 9; // Reset ora pentru ziua nouă
        console.log(`  📅 [Parser] Found day ${currentDay + 1}`);
        continue;
      }
      
      // Detectăm activitate cu oră - multiple formate
      // "🕐 09:00 - Activitate", "09:00 - Activitate", "- 09:00 Activitate", "• 9:00 - Activitate"
      const timeMatch = line.match(/(?:🕐\s*)?(?:[-•]\s*)?(\d{1,2})[:\.](\d{2})\s*[-–:]\s*(.+)/);
      if (timeMatch) {
        if (currentActivity) {
          activities.push(currentActivity);
        }
        
        const hours = parseInt(timeMatch[1]);
        const minutes = parseInt(timeMatch[2]);
        let title = timeMatch[3].trim();
        
        // Curățăm titlul de ** markdown
        title = title.replace(/\*\*/g, '').trim();
        
        const activityDate = new Date(startDate);
        activityDate.setDate(activityDate.getDate() + currentDay);
        activityDate.setHours(hours, minutes, 0, 0);
        
        currentActivity = {
          title: title.substring(0, 100),
          time: activityDate,
        };
        console.log(`  🕐 [Parser] Found activity: "${title}" at ${hours}:${minutes}`);
        continue;
      }
      
      // Detectăm activitate fără oră - format simplu cu bullet
      // "- Vizită la muzeu", "• Explorare parc"
      const bulletMatch = line.match(/^[-•]\s+(.+)/);
      if (bulletMatch && !line.match(/\d{1,2}[:.]\d{2}/)) {
        if (currentActivity) {
          activities.push(currentActivity);
        }
        
        let title = bulletMatch[1].trim();
        title = title.replace(/\*\*/g, '').trim();
        
        const activityDate = new Date(startDate);
        activityDate.setDate(activityDate.getDate() + currentDay);
        activityDate.setHours(defaultHour, 0, 0, 0);
        defaultHour += 2; // Incrementăm cu 2 ore pentru următoarea activitate
        
        currentActivity = {
          title: title.substring(0, 100),
          time: activityDate,
        };
        console.log(`  • [Parser] Found bullet activity: "${title}"`);
        continue;
      }
      
      // Detectăm locație - multiple formate
      // "📍 Locație", "Locație: xyz", "La: xyz"
      // Eliminăm coordonatele dacă sunt incluse (Lat/Lon)
      const locationMatch = line.match(/(?:📍|Locație|Location|La|Unde)[:\s]+(.+)/i);
      if (locationMatch && currentActivity) {
        let location = locationMatch[1].trim().replace(/\*\*/g, '');
        
        // Eliminăm coordonatele din locație (Lat xxx, Lon xxx)
        location = location.replace(/\s*📍?\s*Lat\s*[\d.,]+\s*,?\s*Lon\s*[\d.,]+/gi, '').trim();
        location = location.replace(/\s*\(?\s*[\d.]+\s*,\s*[\d.]+\s*\)?/g, '').trim(); // (47.xxx, 28.xxx)
        
        if (location) {
          currentActivity.location = location;
          console.log(`  📍 [Parser] Found location: "${currentActivity.location}"`);
        }
        continue;
      }
      
      // Detectăm descriere/sfat
      // "💡 Sfat", "Sfat:", "Notă:"
      const detailMatch = line.match(/(?:💡|Sfat|Tip|Notă|Note)[:\s]+(.+)/i);
      if (detailMatch && currentActivity) {
        currentActivity.description = detailMatch[1].trim().substring(0, 200);
        continue;
      }
    }
    
    // Adăugăm ultima activitate
    if (currentActivity) {
      activities.push(currentActivity);
    }
    
    console.log(`📋 [Parser] Total parsed: ${activities.length} activities`);
    return activities;
  }

  /**
   * Generează un titlu inteligent pentru conversație bazat pe primul mesaj
   */
  private generateConversationTitle(message: string): string {
    const lowerMessage = message.toLowerCase();
    
    // Căutăm numărul de zile
    let days = '';
    const daysMatch = lowerMessage.match(/(\d+)\s*(zile|days|zi|day)/);
    if (daysMatch) {
      days = `${daysMatch[1]} zile`;
    } else if (lowerMessage.includes('weekend')) {
      days = '2 zile';
    } else if (lowerMessage.includes('săptămână') || lowerMessage.includes('week')) {
      days = '7 zile';
    }

    // Lista de destinații comune
    const destinations: { [key: string]: string } = {
      'bucurești': 'București',
      'bucharest': 'București',
      'cluj': 'Cluj-Napoca',
      'timișoara': 'Timișoara',
      'timisoara': 'Timișoara',
      'iași': 'Iași',
      'iasi': 'Iași',
      'constanța': 'Constanța',
      'constanta': 'Constanța',
      'brașov': 'Brașov',
      'brasov': 'Brașov',
      'sibiu': 'Sibiu',
      'oradea': 'Oradea',
      'craiova': 'Craiova',
      'mare': 'Litoral',
      'munte': 'Munți',
      'munți': 'Munți',
      'carpați': 'Carpați',
      'paris': 'Paris',
      'roma': 'Roma',
      'rome': 'Roma',
      'londra': 'Londra',
      'london': 'Londra',
      'barcelona': 'Barcelona',
      'amsterdam': 'Amsterdam',
      'viena': 'Viena',
      'vienna': 'Viena',
      'praga': 'Praga',
      'prague': 'Praga',
      'budapest': 'Budapesta',
      'budapesta': 'Budapesta',
      'chișinău': 'Chișinău',
      'chisinau': 'Chișinău',
      'moldova': 'Moldova',
      'bălți': 'Bălți',
      'balti': 'Bălți',
    };

    let destination = '';
    for (const [key, value] of Object.entries(destinations)) {
      if (lowerMessage.includes(key)) {
        destination = value;
        break;
      }
    }

    // Construim titlul
    if (destination && days) {
      return `${destination} - ${days}`;
    } else if (destination) {
      return `Trip to ${destination}`;
    } else if (days) {
      return `${days} trip`;
    } else {
      // Fallback - primele cuvinte
      const words = message.split(' ').slice(0, 5).join(' ');
      return words.length > 40 ? words.substring(0, 40) + '...' : words;
    }
  }

  /**
   * Generează multiple variante de căutare pentru geocoding
   * Ex: "Vizitare la Muzeul Național de Artă" -> ["Muzeul Național de Artă", "Muzeu Artă", "Artă"]
   */
  private generateSearchTerms(title: string, location?: string): string[] {
    const terms: string[] = [];
    
    // 1. Curățăm titlul de prefixe comune
    let titleClean = title
      .replace(/^(Vizită la|Vizitare la|Vizitare|Visit to|Visit|Explorare|Explorează|Vizitează)\s*/i, '')
      .replace(/^(Du-te la|Du-te să|Mergi la|Mergi să)\s*/i, '')
      .replace(/^(Lunch break la|Lunch la|Dinner la|Breakfast la|Mâncare la)\s*/i, '')
      .replace(/\s*(pentru a .+|din Chișinău|din Chisinau)$/i, '') // Elimină sufixe
      .replace(/\s*\(.*\)/, '') // Elimină paranteze
      .trim();
    
    if (titleClean.length > 3) {
      terms.push(titleClean);
    }
    
    // 2. Extragem termeni cheie specifici
    const keywordPatterns = [
      /Muzeu[l]?\s+(?:Național\s+)?(?:de\s+)?([A-Za-zăâîșțĂÂÎȘȚ\s]+)/i,
      /Parc[ul]?\s+([A-Za-zăâîșțĂÂÎȘȚ\s]+)/i,
      /Catedrala\s+([A-Za-zăâîșțĂÂÎȘȚ\s]+)/i,
      /Biserica\s+([A-Za-zăâîșțĂÂÎȘȚ\s]+)/i,
      /Restauran[t]?[ul]?\s+([A-Za-zăâîșțĂÂÎȘȚ\s"']+)/i,
      /Piața\s+([A-Za-zăâîșțĂÂÎȘȚ\s]+)/i,
    ];
    
    for (const pattern of keywordPatterns) {
      const match = title.match(pattern);
      if (match) {
        // Adăugăm match-ul complet
        const fullMatch = match[0].trim();
        if (!terms.includes(fullMatch)) terms.push(fullMatch);
      }
    }
    
    // 3. Căutăm termeni simpli cunoscuți
    const simpleTerms = [
      'Parcul Central', 'Parc Central',
      'Muzeul de Artă', 'Muzeu Artă',
      'Muzeul de Istorie', 'Muzeu Istorie',
      'Muzeul Etnografie', 'Muzeu Etnografie',
      'Catedrala', 'Arcul de Triumf',
      'Piața Centrală', 'Piata Centrala',
      'Grădina Publică', 'Gradina Publica',
    ];
    
    for (const term of simpleTerms) {
      if (title.toLowerCase().includes(term.toLowerCase().substring(0, 5))) {
        if (!terms.includes(term)) terms.push(term);
      }
    }
    
    // 4. Dacă avem locație, extragem primul cuvânt important
    if (location) {
      const locationParts = location.split(',');
      const firstPart = locationParts[0].trim();
      
      // Verificăm dacă NU e o adresă de stradă
      if (!firstPart.toLowerCase().match(/^(strada|bulevardul|str\.|bd\.|aleea)/)) {
        if (!terms.includes(firstPart)) terms.push(firstPart);
      }
    }
    
    // 5. Încercăm variante fără diacritice
    for (const term of [...terms]) {
      const withoutDiacritics = term
        .replace(/ă/g, 'a').replace(/â/g, 'a').replace(/î/g, 'i')
        .replace(/ș/g, 's').replace(/ț/g, 't')
        .replace(/Ă/g, 'A').replace(/Â/g, 'A').replace(/Î/g, 'I')
        .replace(/Ș/g, 'S').replace(/Ț/g, 'T');
      
      if (withoutDiacritics !== term && !terms.includes(withoutDiacritics)) {
        terms.push(withoutDiacritics);
      }
    }
    
    console.log(`🔎 [AI] Search terms for "${title.substring(0, 40)}...": [${terms.slice(0, 4).join(', ')}]`);
    
    return terms.slice(0, 6); // Maxim 6 încercări
  }
}
