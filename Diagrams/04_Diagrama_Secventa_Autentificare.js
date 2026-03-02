!INC Local Scripts.EAConstants-JScript

/*
 * SEQ-1: Diagrama de Secventa – Autentificare utilizator
 * Aplicatia ATLAS – fluxul de login cu email si parola
 *
 * Obiect modelat: procesul de autentificare (de la introducere credentiale pana la navigare)
 * Surse reale din cod:
 *   - login_screen.dart        → AuthBloc.add(AuthLoginPressed)
 *   - auth_bloc.dart            → _onLoginPressed() → authRepository.logIn()
 *   - auth_repository_impl.dart → logIn() → authService.signIn()
 *   - auth_api_service.dart     → POST /auth/signin + salveaza token
 *   - auth.controller.ts        → signin(@Body() dto)
 *   - auth.service.ts           → signin() → findUnique + argon.verify + signToken
 *
 * Reguli prof. Sava N. (Diagrama Secventelor):
 *   - Actorul = element extern, denumire = substantiv
 *   - Obiectul = instanta a unei clase, denumire = substantiv (NU se folosesc
 *     stereotipuri boundary/control/entity — doar Object simplu)
 *   - Mesajul se numeroteaza, poate fi sincron/asincron/return
 *   - Fragmentul (alt) = permite succes si insucces
 *   - Apel de intoarcere = self-call pentru verificari/prelucrari
 *
 * Participanti: Utilizator (Actor), EcranLogin, Sistem, Server, BazaDeDate (Object)
 * Fragment alt: [parola corecta] / [parola incorecta]
 * Mesaje: 12 (inclusiv ramura else din fragment)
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
    Session.Output("SEQ-1: Autentificare utilizator");
    Session.Output("========================================");

    // ========== PARAMETRI DE LAYOUT ==========
    var LIFELINE_WIDTH = 120;
    var LIFELINE_HEIGHT = 650;
    var START_X = 50;
    var SPACING_X = 200;
    var START_Y = 50;

    // ========== PARTICIPANTI (1 actor + 4 obiecte) ==========
    // Regula: doar Actor si Object simplu, FARA stereotipuri

    // 1. Utilizator (Actor) – initiaza logarea
    var actor = thePackage.Elements.AddNew("Utilizator", "Actor");
    actor.Update();

    // 2. EcranLogin (Object) – interfata de login din Flutter (LoginScreen)
    var ecranLogin = thePackage.Elements.AddNew("EcranLogin", "Object");
    ecranLogin.Update();

    // 3. Sistem (Object) – BLoC + Repository + ApiService (parte client abstractizata)
    var sistem = thePackage.Elements.AddNew("Sistem", "Object");
    sistem.Update();

    // 4. Server (Object) – backend NestJS (AuthController + AuthService)
    var server = thePackage.Elements.AddNew("Server", "Object");
    server.Update();

    // 5. BazaDeDate (Object) – PostgreSQL (Prisma ORM)
    var bazaDate = thePackage.Elements.AddNew("BazaDeDate", "Object");
    bazaDate.Update();

    thePackage.Elements.Refresh();
    Session.Output("✓ Creati 5 participanti (1 actor + 4 obiecte)");

    // ========== DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("SEQ-1 Autentificare utilizator", "Sequence");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ========== POZITIONARE LIFELINES ==========
    var currentX = START_X;
    var participants = [actor, ecranLogin, sistem, server, bazaDate];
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

    // ========== FRAGMENT ALT (succes/eroare) ==========
    // Fragmentul permite parcurgerea in situatii de succes si insucces
    var fragment = thePackage.Elements.AddNew("alt", "InteractionFragment");
    fragment.Update();

    // Pozitionam fragmentul sa acopere zona mesajelor 6-10
    var fragL = START_X + LIFELINE_WIDTH - 20;
    var fragT = START_Y + 310;
    var fragR = START_X + (SPACING_X * 4) + LIFELINE_WIDTH + 20;
    var fragB = fragT + 250;
    var fragPos = "l=" + fragL + ";r=" + fragR + ";t=" + fragT + ";b=" + fragB + ";";
    var fragDObj = diagram.DiagramObjects.AddNew(fragPos, "");
    fragDObj.ElementID = fragment.ElementID;
    fragDObj.Sequence = 10;
    fragDObj.Update();

    diagram.DiagramObjects.Refresh();
    Session.Output("✓ Fragment alt creat");

    // ========== MESAJE ==========
    var msgs = [];

    // --- PARTEA COMUNA (inainte de fragment) ---

    // 1. Utilizator → EcranLogin: utilizatorul introduce email si parola
    msgs.push(createMsg(actor, ecranLogin,
        "1. introduceCredentiale(email, parola)", "Synchronous", 1));

    // 2. EcranLogin → Sistem: ecranul trimite cererea de autentificare
    msgs.push(createMsg(ecranLogin, sistem,
        "2. autentificare(email, parola)", "Synchronous", 2));

    // 3. Sistem → Server: cerere HTTP catre backend
    msgs.push(createMsg(sistem, server,
        "3. POST /auth/signin(email, parola)", "Synchronous", 3));

    // 4. Server → BazaDeDate: cauta utilizatorul dupa email
    msgs.push(createMsg(server, bazaDate,
        "4. cautaUtilizator(email)", "Synchronous", 4));

    // 5. BazaDeDate → Server: returneaza datele utilizatorului
    msgs.push(createMsg(bazaDate, server,
        "5. dateUtilizator", "ReturnMessage", 5));

    // 6. Server → Server: apel de intoarcere – verifica parola cu hash Argon2
    msgs.push(createMsg(server, server,
        "6. verificaParola(hash)", "Synchronous", 6));

    // --- FRAGMENT ALT [parola corecta] ---

    // 7. Server → Sistem: returneaza token JWT (ramura succes)
    msgs.push(createMsg(server, sistem,
        "7. tokenAcces + tokenReimprospatare", "ReturnMessage", 7));

    // 8. Sistem → Sistem: apel de intoarcere – salveaza tokenul in stocare securizata
    msgs.push(createMsg(sistem, sistem,
        "8. salveazaTokenLocal()", "Synchronous", 8));

    // 9. Sistem → EcranLogin: emite starea de autentificat
    msgs.push(createMsg(sistem, ecranLogin,
        "9. stareAutentificat", "ReturnMessage", 9));

    // 10. EcranLogin → Utilizator: navigheaza la ecranul principal
    msgs.push(createMsg(ecranLogin, actor,
        "10. navigheazaEcranPrincipal()", "Asynchronous", 10));

    // --- FRAGMENT ALT [parola incorecta] (else) ---

    // 11. Server → Sistem: returneaza eroare de autentificare
    msgs.push(createMsg(server, sistem,
        "11. eroareAutentificare(credentiale invalide)", "ReturnMessage", 11));

    // 12. Sistem → EcranLogin: afiseaza mesajul de eroare
    msgs.push(createMsg(sistem, ecranLogin,
        "12. afiseazaEroare(mesaj)", "ReturnMessage", 12));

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
    Session.Prompt("SEQ-1 Autentificare utilizator creata!", promptOK);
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
