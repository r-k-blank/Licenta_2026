!INC Local Scripts.EAConstants-JScript

/*
 * SEQ-3: Diagrama de Secventa – Apreciere (Like) postare
 * Aplicatia ATLAS – fluxul de apreciere a unei postari din feed
 *
 * Obiect modelat: procesul de like (de la apasare buton pana la notificare)
 * Surse reale din cod:
 *   - feed_post_card.dart   → _toggleLike() → postRepository.likePost()
 *   - post_repository.dart  → likePost() → postApi.likePost()
 *   - post_api_service.dart → POST /posts/{id}/like
 *   - post.controller.ts    → likePost(@Param('id'), userId)
 *   - post.service.ts       → likePost() → prisma.$transaction (like.create + post.update)
 *                              → notificationService.createNotification()
 *   - notification.service.ts → createNotification() → WebSocket + ntfy push
 *
 * Reguli prof. Sava N. (Diagrama Secventelor):
 *   - Actorul = element extern, denumire = substantiv
 *   - Obiectul = instanta a unei clase, denumire = substantiv (FARA stereotipuri)
 *   - Mesajul se numeroteaza, poate fi sincron/asincron/return
 *   - Apel de intoarcere = self-call pentru verificari/prelucrari
 *   - Fragmentul (alt) = permite succes si insucces
 *
 * Participanti: Utilizator (Actor), EcranFeed, Sistem, Server, BazaDeDate (Object)
 * Fragment alt: [postare proprie] nu trimite notificare / [postare straina] trimite
 * Mesaje: 11 (cu self-call optimistic UI + notificare conditionata)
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
    Session.Output("SEQ-3: Apreciere (Like) postare");
    Session.Output("========================================");

    // ========== PARAMETRI DE LAYOUT ==========
    var LIFELINE_WIDTH = 120;
    var LIFELINE_HEIGHT = 650;
    var START_X = 50;
    var SPACING_X = 200;
    var START_Y = 50;

    // ========== PARTICIPANTI (1 actor + 4 obiecte) ==========
    // Regula: doar Actor si Object simplu, FARA stereotipuri

    // 1. Utilizator (Actor) – apasa butonul de like
    var actor = thePackage.Elements.AddNew("Utilizator", "Actor");
    actor.Update();

    // 2. EcranFeed (Object) – cardul postarii din feed (FeedPostCard)
    var ecranFeed = thePackage.Elements.AddNew("EcranFeed", "Object");
    ecranFeed.Update();

    // 3. Sistem (Object) – PostRepository + PostApiService (partea client)
    var sistem = thePackage.Elements.AddNew("Sistem", "Object");
    sistem.Update();

    // 4. Server (Object) – backend NestJS (PostController + PostService)
    var server = thePackage.Elements.AddNew("Server", "Object");
    server.Update();

    // 5. BazaDeDate (Object) – PostgreSQL (Prisma ORM, tabelele Like + Post)
    var bazaDate = thePackage.Elements.AddNew("BazaDeDate", "Object");
    bazaDate.Update();

    thePackage.Elements.Refresh();
    Session.Output("✓ Creati 5 participanti (1 actor + 4 obiecte)");

    // ========== DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("SEQ-3 Apreciere postare", "Sequence");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ========== POZITIONARE LIFELINES ==========
    var currentX = START_X;
    var participants = [actor, ecranFeed, sistem, server, bazaDate];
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

    // ========== FRAGMENT ALT (notificare conditionata) ==========
    // In cod: if (post.userId !== userId) → notifica autorul
    var fragment = thePackage.Elements.AddNew("alt", "InteractionFragment");
    fragment.Update();

    var fragL = START_X + (SPACING_X * 2) + 30;
    var fragT = START_Y + 360;
    var fragR = START_X + (SPACING_X * 3) + LIFELINE_WIDTH + 20;
    var fragB = fragT + 120;
    var fragPos = "l=" + fragL + ";r=" + fragR + ";t=" + fragT + ";b=" + fragB + ";";
    var fragDObj = diagram.DiagramObjects.AddNew(fragPos, "");
    fragDObj.ElementID = fragment.ElementID;
    fragDObj.Sequence = 10;
    fragDObj.Update();

    diagram.DiagramObjects.Refresh();
    Session.Output("✓ Fragment alt creat");

    // ========== MESAJE ==========
    var msgs = [];

    // 1. Utilizator → EcranFeed: apasa butonul de apreciere (like)
    msgs.push(createMsg(actor, ecranFeed,
        "1. apasaButonApreciere()", "Synchronous", 1));

    // 2. EcranFeed → EcranFeed: apel de intoarcere – actualizeaza interfata optimistic
    //    (in cod: _toggleLike() face setState inainte de request)
    msgs.push(createMsg(ecranFeed, ecranFeed,
        "2. actualizeazaInterfata()", "Synchronous", 2));

    // 3. EcranFeed → Sistem: trimite cererea de apreciere
    msgs.push(createMsg(ecranFeed, sistem,
        "3. apreciazaPostare(postareId)", "Synchronous", 3));

    // 4. Sistem → Server: cerere HTTP catre backend
    msgs.push(createMsg(sistem, server,
        "4. POST /posts/{id}/like", "Synchronous", 4));

    // 5. Server → BazaDeDate: salveaza aprecierea si incrementeaza contorul (tranzactie)
    msgs.push(createMsg(server, bazaDate,
        "5. salveazaAprecierea() + incrementeazaContor()", "Synchronous", 5));

    // 6. BazaDeDate → Server: confirma salvarea
    msgs.push(createMsg(bazaDate, server,
        "6. apreciereSalvata", "ReturnMessage", 6));

    // 7. Server → Server: apel de intoarcere – creeaza notificare pentru autor
    //    Fragment alt: [postare straina] → creeaza notificare
    //    In cod: if (post.userId !== userId) → createNotification()
    msgs.push(createMsg(server, server,
        "7. creeazaNotificare(tip: apreciere)", "Synchronous", 7));

    // 8. Server → Sistem: returneaza rezultatul
    msgs.push(createMsg(server, sistem,
        "8. rezultatApreciere", "ReturnMessage", 8));

    // 9. Sistem → EcranFeed: confirma operatia
    msgs.push(createMsg(sistem, ecranFeed,
        "9. confirmare", "ReturnMessage", 9));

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
    Session.Output("Participanti: 5 | Mesaje: " + msgs.length + " | Fragment: alt");
    Session.Output("========================================");
    Session.Prompt("SEQ-3 Apreciere postare creata!", promptOK);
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
