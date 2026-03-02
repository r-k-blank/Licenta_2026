!INC Local Scripts.EAConstants-JScript

/*
 * SEQ-2: Diagrama de Secventa – Trimitere mesaj in chat
 * Aplicatia ATLAS – fluxul de trimitere a unui mesaj text intr-o conversatie
 *
 * Obiect modelat: procesul de trimitere mesaj (de la scriere pana la livrare)
 * Surse reale din cod:
 *   - chat_screen.dart         → _sendMessage() → ChatBloc.add(SendMessage)
 *   - chat_bloc.dart           → _onSendMessage() → chatApi.sendMessageInConversation()
 *   - chat_api_service.dart    → POST /chat/conversations/{id}/messages
 *   - chat.controller.ts       → sendMessageInConversation()
 *   - chat.service.ts          → sendMessageInConversation() → prisma.$transaction
 *                                 → notificationService.sendChatMessage()
 *   - notification.gateway.ts  → sendMessageToUser() → WebSocket emit('new_message')
 *
 * Reguli prof. Sava N. (Diagrama Secventelor):
 *   - Actorul = element extern, denumire = substantiv
 *   - Obiectul = instanta a unei clase, denumire = substantiv (FARA stereotipuri)
 *   - Mesajul se numeroteaza, poate fi sincron/asincron/return
 *   - Apel de intoarcere = self-call pentru verificari/prelucrari
 *
 * Participanti: Expeditor (Actor), EcranChat, Sistem, Server, BazaDeDate (Object)
 * Mesaje: 10 (cu self-call-uri si return-uri)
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
    Session.Output("SEQ-2: Trimitere mesaj in chat");
    Session.Output("========================================");

    // ========== PARAMETRI DE LAYOUT ==========
    var LIFELINE_WIDTH = 120;
    var LIFELINE_HEIGHT = 600;
    var START_X = 50;
    var SPACING_X = 200;
    var START_Y = 50;

    // ========== PARTICIPANTI (1 actor + 4 obiecte) ==========
    // Regula: doar Actor si Object simplu, FARA stereotipuri

    // 1. Expeditor (Actor) – utilizatorul care trimite mesajul
    var actor = thePackage.Elements.AddNew("Expeditor", "Actor");
    actor.Update();

    // 2. EcranChat (Object) – interfata de chat din Flutter (ChatScreen)
    var ecranChat = thePackage.Elements.AddNew("EcranChat", "Object");
    ecranChat.Update();

    // 3. Sistem (Object) – ChatBloc + ChatApiService (partea client)
    var sistem = thePackage.Elements.AddNew("Sistem", "Object");
    sistem.Update();

    // 4. Server (Object) – backend NestJS (ChatController + ChatService)
    var server = thePackage.Elements.AddNew("Server", "Object");
    server.Update();

    // 5. BazaDeDate (Object) – PostgreSQL (Prisma ORM, tabelele Message + Conversation)
    var bazaDate = thePackage.Elements.AddNew("BazaDeDate", "Object");
    bazaDate.Update();

    thePackage.Elements.Refresh();
    Session.Output("✓ Creati 5 participanti (1 actor + 4 obiecte)");

    // ========== DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("SEQ-2 Trimitere mesaj in chat", "Sequence");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ========== POZITIONARE LIFELINES ==========
    var currentX = START_X;
    var participants = [actor, ecranChat, sistem, server, bazaDate];
    for (var i = 0; i < participants.length; i++) {
        var posStr = "l=" + currentX + ";r=" + (currentX + LIFELINE_WIDTH) +
                     ";t=" + START_Y + ";b=" + (START_Y + LIFELINE_HEIGHT) + ";";
        var dObj = diagram.DiagramObjects.AddNew(posStr, "");
        dObj.ElementID = participants[i].ElementID;
        dObj.Sequence = i + 1;
        dObj.Update();
        currentX += SPACING_X;
    }
    diagram.DiagramObjects.Refresh();
    Session.Output("✓ Lifelines pozitionate");

    // ========== MESAJE (10) ==========
    var msgs = [];

    // 1. Expeditor → EcranChat: utilizatorul scrie mesajul si apasa trimitere
    msgs.push(createMsg(actor, ecranChat,
        "1. scrieTextMesaj(continut)", "Synchronous", 1));

    // 2. EcranChat → Sistem: trimite evenimentul SendMessage catre BLoC
    msgs.push(createMsg(ecranChat, sistem,
        "2. trimiteMesaj(conversatieId, continut)", "Synchronous", 2));

    // 3. Sistem → Server: cerere HTTP catre backend
    msgs.push(createMsg(sistem, server,
        "3. POST /chat/conversations/{id}/messages", "Synchronous", 3));

    // 4. Server → BazaDeDate: salveaza mesajul si actualizeaza conversatia (tranzactie)
    msgs.push(createMsg(server, bazaDate,
        "4. creeazaMesaj() + actualizeazaConversatia()", "Synchronous", 4));

    // 5. BazaDeDate → Server: confirma salvarea
    msgs.push(createMsg(bazaDate, server,
        "5. mesajCreat", "ReturnMessage", 5));

    // 6. Server → Server: apel de intoarcere – trimite notificare WebSocket destinatarului
    msgs.push(createMsg(server, server,
        "6. trimiteNotificareWebSocket(destinatarId)", "Synchronous", 6));

    // 7. Server → Sistem: returneaza mesajul salvat
    msgs.push(createMsg(server, sistem,
        "7. mesajSalvat", "ReturnMessage", 7));

    // 8. Sistem → Sistem: apel de intoarcere – adauga mesajul in lista locala
    msgs.push(createMsg(sistem, sistem,
        "8. actualizeazaListaMesaje()", "Synchronous", 8));

    // 9. Sistem → EcranChat: confirma trimiterea
    msgs.push(createMsg(sistem, ecranChat,
        "9. confirmareTrimitere", "ReturnMessage", 9));

    // 10. EcranChat → Expeditor: afiseaza mesajul trimis in conversatie
    msgs.push(createMsg(ecranChat, actor,
        "10. afiseazaMesajulTrimis()", "Asynchronous", 10));

    // ========== ADAUGA PE DIAGRAMA ==========
    for (var j = 0; j < msgs.length; j++) {
        var dl = diagram.DiagramLinks.AddNew("", "");
        dl.ConnectorID = msgs[j].ConnectorID;
        dl.Update();
    }

    diagram.DiagramLinks.Refresh();
    Repository.ReloadDiagram(diagram.DiagramID);

    Session.Output("========================================");
    Session.Output("DIAGRAMA CREATA CU SUCCES!");
    Session.Output("Participanti: 5 | Mesaje: " + msgs.length);
    Session.Output("========================================");
    Session.Prompt("SEQ-2 Trimitere mesaj in chat creata!", promptOK);
}

// Creeaza un mesaj de secventa intre doua elemente
function createMsg(source, target, label, subtype, seqNo) {
    var msg = source.Connectors.AddNew(label, "Sequence");
    msg.SupplierID = target.ElementID;
    msg.Subtype = subtype;
    msg.SequenceNo = seqNo;
    msg.Update();
    return msg;
}

main();
