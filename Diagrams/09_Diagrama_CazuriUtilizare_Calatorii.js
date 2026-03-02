!INC Local Scripts.EAConstants-JScript

/*
 * UC-3 Diagrama de Cazuri de Utilizare - Interactiune Sociala
 * Modulul Social: creare postare, apreciere, comentariu,
 * urmarire utilizator, vizualizare profil
 * Bazat pe: community_feed_screen.dart, profile_screen.dart,
 *           public_profile_screen.dart, comments_screen.dart,
 *           post.controller.ts, comment.controller.ts, user.controller.ts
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
    Session.Output("UC-3 DIAGRAMA CAZURI DE UTILIZARE");
    Session.Output("Interactiune Sociala");
    Session.Output("========================================");

    // ========== ACTORI ==========
    var actorUtilizator = thePackage.Elements.AddNew("Utilizator", "Actor");
    actorUtilizator.Update();

    var actorBackend = thePackage.Elements.AddNew("ServiciuBackend", "Actor");
    actorBackend.Update();

    // ========== GRANITA SISTEMULUI ==========
    var boundary = thePackage.Elements.AddNew("Modulul Social", "Boundary");
    boundary.Update();

    // ========== CAZURI DE UTILIZARE ==========
    var ucCrearePostare = thePackage.Elements.AddNew("Creare Postare", "UseCase");
    ucCrearePostare.Update();

    var ucApecierePostare = thePackage.Elements.AddNew("Apreciere Postare", "UseCase");
    ucApecierePostare.Update();

    var ucAdaugareComentariu = thePackage.Elements.AddNew("Adaugare Comentariu", "UseCase");
    ucAdaugareComentariu.Update();

    var ucUrmarireUtilizator = thePackage.Elements.AddNew("Urmarire Utilizator", "UseCase");
    ucUrmarireUtilizator.Update();

    var ucVizualizareProfil = thePackage.Elements.AddNew("Vizualizare Profil", "UseCase");
    ucVizualizareProfil.Update();

    // UC dependenta obligatorie (include target)
    var ucIncarcareImagine = thePackage.Elements.AddNew("Incarcare Imagine", "UseCase");
    ucIncarcareImagine.Update();

    // UC extensie optionala (extend source)
    var ucRaspunsComentariu = thePackage.Elements.AddNew("Raspuns Comentariu", "UseCase");
    ucRaspunsComentariu.Update();

    thePackage.Elements.Refresh();

    // ========== DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("UC-3 Interactiune Sociala", "Use Case");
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
    placeDiagramObject(diagram, ucCrearePostare, ucX, yStart, ucW, ucH, 4);
    placeDiagramObject(diagram, ucApecierePostare, ucX, yStart + yStep, ucW, ucH, 5);
    placeDiagramObject(diagram, ucAdaugareComentariu, ucX, yStart + yStep * 2, ucW, ucH, 6);
    placeDiagramObject(diagram, ucUrmarireUtilizator, ucX, yStart + yStep * 3, ucW, ucH, 7);
    placeDiagramObject(diagram, ucVizualizareProfil, ucX, yStart + yStep * 4, ucW, ucH, 8);
    placeDiagramObject(diagram, ucIncarcareImagine, ucX, yStart + yStep * 5, ucW, ucH, 9);
    placeDiagramObject(diagram, ucRaspunsComentariu, ucX, yStart + yStep * 6, ucW, ucH, 10);

    diagram.DiagramObjects.Refresh();

    // ========== RELATII ==========
    var rels = [];

    // Asocieri: Utilizator <-> Use Cases
    rels.push(addAssoc(actorUtilizator, ucCrearePostare));
    rels.push(addAssoc(actorUtilizator, ucApecierePostare));
    rels.push(addAssoc(actorUtilizator, ucAdaugareComentariu));
    rels.push(addAssoc(actorUtilizator, ucUrmarireUtilizator));
    rels.push(addAssoc(actorUtilizator, ucVizualizareProfil));

    // Asocieri: ServiciuBackend <-> Use Cases
    rels.push(addAssoc(actorBackend, ucIncarcareImagine));
    rels.push(addAssoc(actorBackend, ucCrearePostare));

    // Include: baza -> dependenta obligatorie
    // Creare Postare «include» -> Incarcare Imagine
    var incl1 = ucCrearePostare.Connectors.AddNew("include", "UseCase");
    incl1.SupplierID = ucIncarcareImagine.ElementID;
    incl1.Stereotype = "include";
    incl1.Update();
    rels.push(incl1);

    // Extend: extensie optionala -> baza
    // Raspuns Comentariu «extend» -> Adaugare Comentariu
    var ext1 = ucRaspunsComentariu.Connectors.AddNew("extend", "UseCase");
    ext1.SupplierID = ucAdaugareComentariu.ElementID;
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
    Session.Prompt("UC-3 Interactiune Sociala creata!", promptOK);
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
