!INC Local Scripts.EAConstants-JScript

/*
 * UC-1 Diagrama de Cazuri de Utilizare - Autentificare Utilizator
 * Modulul Autentificare: inregistrare, autentificare, recuperare parola,
 * logout, editare profil, reimprospatare token, autentificare Google
 * Bazat pe: login_screen.dart, register_screen.dart, auth_screen.dart,
 *           edit_profile_screen.dart, auth_bloc.dart, auth.controller.ts,
 *           user.controller.ts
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
    Session.Output("UC-1 DIAGRAMA CAZURI DE UTILIZARE");
    Session.Output("Autentificare Utilizator");
    Session.Output("========================================");

    // ========== ACTORI ==========
    var actorUtilizator = thePackage.Elements.AddNew("Utilizator", "Actor");
    actorUtilizator.Update();

    var actorBackend = thePackage.Elements.AddNew("ServiciuBackend", "Actor");
    actorBackend.Update();

    // ========== GRANITA SISTEMULUI ==========
    var boundary = thePackage.Elements.AddNew("Modulul Autentificare", "Boundary");
    boundary.Update();

    // ========== CAZURI DE UTILIZARE ==========
    var ucAutentificare = thePackage.Elements.AddNew("Autentificare", "UseCase");
    ucAutentificare.Update();

    var ucInregistrare = thePackage.Elements.AddNew("Inregistrare", "UseCase");
    ucInregistrare.Update();

    var ucEditareProfil = thePackage.Elements.AddNew("Editare Profil", "UseCase");
    ucEditareProfil.Update();

    var ucDeconectare = thePackage.Elements.AddNew("Deconectare", "UseCase");
    ucDeconectare.Update();

    var ucReimprospatareToken = thePackage.Elements.AddNew("Reimprospatare Token", "UseCase");
    ucReimprospatareToken.Update();

    // UC dependenta obligatorie (include target)
    var ucValidareCredentiale = thePackage.Elements.AddNew("Validare Credentiale", "UseCase");
    ucValidareCredentiale.Update();

    // UC extensie optionala (extend source)
    var ucAutentificareGoogle = thePackage.Elements.AddNew("Autentificare Google", "UseCase");
    ucAutentificareGoogle.Update();

    thePackage.Elements.Refresh();

    // ========== DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("UC-1 Autentificare Utilizator", "Use Case");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ========== POZITIONARE ==========
    var ucX = 250;
    var ucW = 300;
    var ucH = 50;
    var yStep = 70;
    var yStart = 80;

    // Actori: stanga si dreapta
    placeDiagramObject(diagram, actorUtilizator, 50, 220, 60, 100, 1);
    placeDiagramObject(diagram, actorBackend, 680, 220, 60, 100, 2);

    // Boundary (contine toate UC-urile)
    placeDiagramObject(diagram, boundary, 170, 40, 450, 520, 3);

    // Use cases in interiorul granitei
    placeDiagramObject(diagram, ucAutentificare, ucX, yStart, ucW, ucH, 4);
    placeDiagramObject(diagram, ucInregistrare, ucX, yStart + yStep, ucW, ucH, 5);
    placeDiagramObject(diagram, ucEditareProfil, ucX, yStart + yStep * 2, ucW, ucH, 6);
    placeDiagramObject(diagram, ucDeconectare, ucX, yStart + yStep * 3, ucW, ucH, 7);
    placeDiagramObject(diagram, ucReimprospatareToken, ucX, yStart + yStep * 4, ucW, ucH, 8);
    placeDiagramObject(diagram, ucValidareCredentiale, ucX, yStart + yStep * 5, ucW, ucH, 9);
    placeDiagramObject(diagram, ucAutentificareGoogle, ucX, yStart + yStep * 6, ucW, ucH, 10);

    diagram.DiagramObjects.Refresh();

    // ========== RELATII ==========
    var rels = [];

    // Asocieri: Utilizator <-> Use Cases
    rels.push(addAssoc(actorUtilizator, ucAutentificare));
    rels.push(addAssoc(actorUtilizator, ucInregistrare));
    rels.push(addAssoc(actorUtilizator, ucEditareProfil));
    rels.push(addAssoc(actorUtilizator, ucDeconectare));

    // Asocieri: ServiciuBackend <-> Use Cases
    rels.push(addAssoc(actorBackend, ucValidareCredentiale));
    rels.push(addAssoc(actorBackend, ucReimprospatareToken));

    // Include: baza -> dependenta obligatorie
    // Autentificare «include» -> Validare Credentiale
    var incl1 = ucAutentificare.Connectors.AddNew("include", "UseCase");
    incl1.SupplierID = ucValidareCredentiale.ElementID;
    incl1.Stereotype = "include";
    incl1.Update();
    rels.push(incl1);

    // Extend: extensie optionala -> baza
    // Autentificare Google «extend» -> Autentificare
    var ext1 = ucAutentificareGoogle.Connectors.AddNew("extend", "UseCase");
    ext1.SupplierID = ucAutentificare.ElementID;
    ext1.Stereotype = "extend";
    ext1.Update();
    rels.push(ext1);

    // Adaugare legaturi pe diagrama
    for (var i = 0; i < rels.length; i++) {
        addDiagramLink(diagram, rels[i]);
    }

    diagram.DiagramLinks.Refresh();
    Repository.ReloadDiagram(diagram.DiagramID);

    Session.Output("========================================");
    Session.Output("DIAGRAMA CREATA CU SUCCES!");
    Session.Output("Actori: 2 | Cazuri de utilizare: 7");
    Session.Output("Include: 1 | Extend: 1");
    Session.Output("========================================");
    Session.Prompt("UC-1 Autentificare Utilizator creata!", promptOK);
}

function addAssoc(source, target) {
    var conn = source.Connectors.AddNew("", "Association");
    conn.SupplierID = target.ElementID;
    conn.Update();
    return conn;
}

function placeDiagramObject(diagram, element, x, y, w, h, seq) {
    var posStr = "l=" + x + ";r=" + (x + w) + ";t=" + y + ";b=" + (y + h) + ";";
    var dObj = diagram.DiagramObjects.AddNew(posStr, "");
    dObj.ElementID = element.ElementID;
    dObj.Sequence = seq;
    dObj.Update();
}

function addDiagramLink(diagram, connector) {
    var dl = diagram.DiagramLinks.AddNew("", "");
    dl.ConnectorID = connector.ConnectorID;
    dl.Update();
}

main();
