!INC Local Scripts.EAConstants-JScript

/*
 * COL-2: Diagrama de Colaborare – Urmarire utilizator (Follow)
 * Aplicatia ATLAS – organizarea structurala a obiectelor in fluxul de follow
 *
 * Obiect modelat: colaborarea cand un utilizator urmareste alt utilizator
 *                 (inclusiv scenariul cu cont privat → cerere de urmarire)
 * Surse reale din cod:
 *   - public_profile_screen.dart → buton Follow → userRepository.followUser()
 *   - user_api_service.dart      → POST /users/{id}/follow
 *   - user.controller.ts         → followUser(followerId, targetUserId)
 *   - user.service.ts            → followUser() → status = isPrivate ? 'pending' : 'active'
 *                                  → notificationService.createNotification(tip: follow_request|new_follower)
 *   - user.controller.ts         → POST /users/me/requests/{id}/accept (acceptare cerere)
 *   - user.service.ts            → acceptFollowRequest() → Follow.status = 'active'
 *
 * Reguli prof. Sava N. (Diagrama de Colaborare):
 *   - Accentul pe organizarea structurala a obiectelor
 *   - Mesajele se numeroteaza (1:, 2:, 3:...)
 *   - Se pot vizualiza conditii (ex: [cont privat], [cont public])
 *   - Sageti intre obiecte cu etichete numerotate
 *
 * Obiecte: solicitant, ecranProfil, sistem, server, bazaDeDate
 * Mesaje: 7 (numerotate, cu conditii)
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
    Session.Output("COL-2: Urmarire utilizator (Follow)");
    Session.Output("========================================");

    var START_X = 50;
    var START_Y = 50;
    var OBJ_W = 220;
    var OBJ_H = 60;

    // ========== OBIECTE (5) ==========
    // Regula: notatie obiect = numeInstanta : NumeClasa

    // solicitant – utilizatorul care vrea sa urmareasca
    var objSolicitant = thePackage.Elements.AddNew("solicitant : Utilizator", "Object");
    objSolicitant.Update();

    // ecranProfil – profilul public al utilizatorului tinta
    var objEcran = thePackage.Elements.AddNew("ecranProfil : EcranProfil", "Object");
    objEcran.Update();

    // sistem – UserRepository + UserApiService (partea client abstractizata)
    var objSistem = thePackage.Elements.AddNew("sistem : Sistem", "Object");
    objSistem.Update();

    // server – backend (UserController + UserService + NotificationService)
    var objServer = thePackage.Elements.AddNew("server : Server", "Object");
    objServer.Update();

    // bazaDeDate – PostgreSQL (tabelele Follow + Notification + User)
    var objBD = thePackage.Elements.AddNew("bazaDeDate : BazaDeDate", "Object");
    objBD.Update();

    thePackage.Elements.Refresh();
    Session.Output("✓ Create 5 obiecte");

    // ========== DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("COL-2 Urmarire utilizator (Follow)", "Collaboration");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ========== POZITIONARE (organizare structurala) ==========
    // Layout: Solicitant stanga, EcranProfil centru-sus,
    //         Sistem centru, Server dreapta, BazaDeDate dreapta-jos

    // Solicitant – stanga
    placeDiagramObject(diagram, objSolicitant, START_X, START_Y + 120, OBJ_W, OBJ_H, 1);

    // EcranProfil – centru sus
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

    // 1. Solicitant → EcranProfil: apasa butonul de urmarire
    rels.push(addMsg(objSolicitant, objEcran, "1: apasaUrmarire()"));

    // 2. EcranProfil → Sistem: trimite cererea de urmarire
    rels.push(addMsg(objEcran, objSistem, "2: urmarestUtilizator(utilizatorId)"));

    // 3. Sistem → Server: cerere HTTP POST catre backend
    rels.push(addMsg(objSistem, objServer, "3: POST /users/{id}/follow"));

    // 4. Server → BazaDeDate: verifica confidentialitate si creeaza inregistrarea
    //    In cod: status = isPrivate ? 'pending' : 'active'
    rels.push(addMsg(objServer, objBD,
        "4: [cont privat] creeazaCerere(stare: asteptare)"));

    // 5. Server → BazaDeDate: pentru cont public, activeaza direct
    rels.push(addMsg(objServer, objBD,
        "5: [cont public] activeazaUrmarire(stare: activ)"));

    // 6. Server → Server: creeaza notificare pentru utilizatorul tinta
    //    In cod: createNotification(tip: follow_request | new_follower)
    rels.push(addMsg(objServer, objServer,
        "6: creeazaNotificare(tip: urmarire)"));

    // 7. Server → Sistem: returneaza rezultatul (stare: activ sau asteptare)
    rels.push(addMsg(objServer, objSistem,
        "7: rezultatUrmarire(stare)"));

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
    Session.Prompt("COL-2 Urmarire utilizator (Follow) creata!", promptOK);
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
