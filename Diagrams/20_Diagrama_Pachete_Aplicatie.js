!INC Local Scripts.EAConstants-JScript

/*
 * COL-3: Diagrama de Colaborare – Planificare calatorie cu AI
 * Aplicatia ATLAS – organizarea structurala a obiectelor in fluxul de planificare AI
 *
 * Obiect modelat: colaborarea de la intrebarea utilizatorului catre AI
 *                 pana la crearea unei calatorii din itinerariul generat
 * Surse reale din cod:
 *   - ai_trip_planner_screen.dart → _sendMessage() → aiChatService.sendMessageToConversation()
 *   - ai_chat_service.dart        → POST /ai/conversations/{id}/messages
 *                                  → POST /ai/conversations/{id}/create-trip
 *   - ai.controller.ts            → sendMessage(), createTripFromConversation()
 *   - ai.service.ts               → chat() → Ollama HTTP + RAG (retrieveContext)
 *                                  → createTripFromConversation() → parseActivitiesFromText()
 *   - trip.service.ts             → prisma.trip.create() + prisma.activity.create()
 *
 * Reguli prof. Sava N. (Diagrama de Colaborare):
 *   - Accentul pe organizarea structurala a obiectelor
 *   - Mesajele se numeroteaza (1:, 2:, 3:...)
 *   - Sageti intre obiecte cu etichete numerotate
 *   - Se pot vizualiza conditii, iteratii, valori returnate
 *
 * Obiecte: utilizator, ecranPlanificator, sistem, server, bazaDeDate
 * Mesaje: 7 (numerotate)
 */
function main() {
    var thePackage as EA.Package;
    thePackage = Repository.GetTreeSelectedPackage();

    if (thePackage == null) {
        Session.Prompt("Selectati un pachet mai intai!", promptOK);
        return;
    }

    Repository.EnsureOutputVisible("Script");
    Session.Output("========================================");
    Session.Output("COL-3: Planificare calatorie cu AI");
    Session.Output("========================================");

    var START_X = 50;
    var START_Y = 50;
    var OBJ_W = 220;
    var OBJ_H = 60;

    // ========== OBIECTE (5) ==========
    // Regula: notatie obiect = numeInstanta : NumeClasa

    // utilizator – cel care interactioneaza cu AI-ul
    var objUtilizator = thePackage.Elements.AddNew("utilizator : Utilizator", "Object");
    objUtilizator.Update();

    // ecranPlanificator – interfata de chat AI (AiTripPlannerScreen)
    var objEcran = thePackage.Elements.AddNew("ecranPlanificator : EcranPlanificator", "Object");
    objEcran.Update();

    // sistem – AiChatService (partea client abstractizata)
    var objSistem = thePackage.Elements.AddNew("sistem : Sistem", "Object");
    objSistem.Update();

    // server – backend (AiController + AiService + Ollama + TripService)
    var objServer = thePackage.Elements.AddNew("server : Server", "Object");
    objServer.Update();

    // bazaDeDate – PostgreSQL (AiConversation + AiMessage + Trip + Activity)
    var objBD = thePackage.Elements.AddNew("bazaDeDate : BazaDeDate", "Object");
    objBD.Update();

    thePackage.Elements.Refresh();
    Session.Output("✓ Create 5 obiecte");

    // ========== DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("COL-3 Planificare calatorie cu AI", "Collaboration");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ========== POZITIONARE (organizare structurala) ==========
    // Layout: Utilizator stanga, EcranPlanificator centru-sus,
    //         Sistem centru, Server dreapta, BazaDeDate dreapta-jos

    // Utilizator – stanga
    placeDiagramObject(diagram, objUtilizator, START_X, START_Y + 120, OBJ_W, OBJ_H, 1);

    // EcranPlanificator – centru sus
    placeDiagramObject(diagram, objEcran, START_X + 300, START_Y, OBJ_W, OBJ_H, 2);

    // Sistem – centru
    placeDiagramObject(diagram, objSistem, START_X + 300, START_Y + 200, OBJ_W, OBJ_H, 3);

    // Server – dreapta
    placeDiagramObject(diagram, objServer, START_X + 600, START_Y + 100, OBJ_W, OBJ_H, 4);

    // BazaDeDate – dreapta jos
    placeDiagramObject(diagram, objBD, START_X + 600, START_Y + 300, OBJ_W, OBJ_H, 5);

    diagram.DiagramObjects.Refresh();
    Session.Output("✓ Obiecte pozitionate");

    // ========== MESAJE DE COLABORARE (numerotate) ==========
    var rels = [];

    // 1. Utilizator → EcranPlanificator: trimite intrebarea in chat
    rels.push(addMsg(objUtilizator, objEcran, "1: trimiteIntrebare(text)"));

    // 2. EcranPlanificator → Sistem: trimite mesajul catre serviciul AI
    rels.push(addMsg(objEcran, objSistem, "2: trimiteMesaj(conversatieId, mesaj)"));

    // 3. Sistem → Server: cerere HTTP POST catre backend
    rels.push(addMsg(objSistem, objServer, "3: POST /ai/conversations/{id}/messages"));

    // 4. Server → BazaDeDate: salveaza mesajul si raspunsul AI
    //    Intern: server face RAG (retrieveContext) + Ollama chat
    rels.push(addMsg(objServer, objBD, "4: salveazaMesajeSiRaspuns()"));

    // 5. Server → Sistem: returneaza raspunsul generat de AI
    rels.push(addMsg(objServer, objSistem, "5: raspunsGenerat"));

    // 6. Utilizator → EcranPlanificator: salveaza itinerariul ca o calatorie
    //    (apasa butonul de salvare dupa ce AI genereaza itinerarul)
    rels.push(addMsg(objUtilizator, objEcran, "6: salveazaCalatorie(titlu, buget, data)"));

    // 7. Sistem → Server: creeaza calatoria din conversatia AI
    rels.push(addMsg(objSistem, objServer, "7: POST /ai/conversations/{id}/create-trip"));

    // ========== ADAUGA PE DIAGRAMA ==========
    for (var i = 0; i < rels.length; i++) {
        addDiagramLink(diagram, rels[i]);
    }

    diagram.DiagramLinks.Refresh();
    Repository.ReloadDiagram(diagram.DiagramID);

    Session.Output("========================================");
    Session.Output("DIAGRAMA CREATA CU SUCCES!");
    Session.Output("Obiecte: 5 | Mesaje: " + rels.length);
    Session.Output("========================================");
    Session.Prompt("COL-3 Planificare calatorie cu AI creata!", promptOK);
}

// Creeaza un mesaj de colaborare (Association cu directie)
function addMsg(source, target, label) {
    var conn = source.Connectors.AddNew(label, "Association");
    conn.SupplierID = target.ElementID;
    conn.Direction = "Source -> Destination";
    conn.Update();
    return conn;
}

// Pozitioneaza un obiect pe diagrama
function placeDiagramObject(diagram, element, x, y, w, h, seq) {
    var posStr = "l=" + x + ";r=" + (x + w) + ";t=" + y + ";b=" + (y + h) + ";";
    var dObj = diagram.DiagramObjects.AddNew(posStr, "");
    dObj.ElementID = element.ElementID;
    dObj.Sequence = seq;
    dObj.Update();
}

// Adauga un conector pe diagrama
function addDiagramLink(diagram, connector) {
    var dl = diagram.DiagramLinks.AddNew("", "");
    dl.ConnectorID = connector.ConnectorID;
    dl.Update();
}

main();
