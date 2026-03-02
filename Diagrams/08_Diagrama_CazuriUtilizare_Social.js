!INC Local Scripts.EAConstants-JScript

/*
 * UC-2 Diagrama de Cazuri de Utilizare - Planificare Calatorie
 * Modulul Calatorii: creare calatorie, adaugare activitate,
 * vizualizare itinerariu, optimizare traseu, gestionare favorite
 * Bazat pe: trips_list_screen.dart, trip_detail_screen.dart,
 *           routing_service.dart, trip.controller.ts, trip.service.ts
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
    Session.Output("UC-2 DIAGRAMA CAZURI DE UTILIZARE");
    Session.Output("Planificare Calatorie");
    Session.Output("========================================");

    // ========== ACTORI ==========
    var actorUtilizator = thePackage.Elements.AddNew("Utilizator", "Actor");
    actorUtilizator.Update();

    var actorRutare = thePackage.Elements.AddNew("ServiciuRutare", "Actor");
    actorRutare.Update();

    // ========== GRANITA SISTEMULUI ==========
    var boundary = thePackage.Elements.AddNew("Modulul Calatorii", "Boundary");
    boundary.Update();

    // ========== CAZURI DE UTILIZARE ==========
    var ucCreareCalatorie = thePackage.Elements.AddNew("Creare Calatorie", "UseCase");
    ucCreareCalatorie.Update();

    var ucAdaugareActivitate = thePackage.Elements.AddNew("Adaugare Activitate", "UseCase");
    ucAdaugareActivitate.Update();

    var ucVizualizareItinerariu = thePackage.Elements.AddNew("Vizualizare Itinerariu", "UseCase");
    ucVizualizareItinerariu.Update();

    var ucOptimizareTraseu = thePackage.Elements.AddNew("Optimizare Traseu", "UseCase");
    ucOptimizareTraseu.Update();

    var ucGestionareFavorite = thePackage.Elements.AddNew("Gestionare Favorite", "UseCase");
    ucGestionareFavorite.Update();

    // UC dependenta obligatorie (include target)
    var ucValidareDate = thePackage.Elements.AddNew("Validare Date", "UseCase");
    ucValidareDate.Update();

    // UC extensie optionala (extend source)
    var ucPlanificareAI = thePackage.Elements.AddNew("Planificare AI", "UseCase");
    ucPlanificareAI.Update();

    thePackage.Elements.Refresh();

    // ========== DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("UC-2 Planificare Calatorie", "Use Case");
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
    placeDiagramObject(diagram, actorRutare, 680, 220, 60, 100, 2);

    // Boundary (contine toate UC-urile)
    placeDiagramObject(diagram, boundary, 170, 40, 450, 520, 3);

    // Use cases in interiorul granitei
    placeDiagramObject(diagram, ucCreareCalatorie, ucX, yStart, ucW, ucH, 4);
    placeDiagramObject(diagram, ucAdaugareActivitate, ucX, yStart + yStep, ucW, ucH, 5);
    placeDiagramObject(diagram, ucVizualizareItinerariu, ucX, yStart + yStep * 2, ucW, ucH, 6);
    placeDiagramObject(diagram, ucOptimizareTraseu, ucX, yStart + yStep * 3, ucW, ucH, 7);
    placeDiagramObject(diagram, ucGestionareFavorite, ucX, yStart + yStep * 4, ucW, ucH, 8);
    placeDiagramObject(diagram, ucValidareDate, ucX, yStart + yStep * 5, ucW, ucH, 9);
    placeDiagramObject(diagram, ucPlanificareAI, ucX, yStart + yStep * 6, ucW, ucH, 10);

    diagram.DiagramObjects.Refresh();

    // ========== RELATII ==========
    var rels = [];

    // Asocieri: Utilizator <-> Use Cases
    rels.push(addAssoc(actorUtilizator, ucCreareCalatorie));
    rels.push(addAssoc(actorUtilizator, ucAdaugareActivitate));
    rels.push(addAssoc(actorUtilizator, ucVizualizareItinerariu));
    rels.push(addAssoc(actorUtilizator, ucGestionareFavorite));

    // Asocieri: ServiciuRutare <-> Use Cases
    rels.push(addAssoc(actorRutare, ucOptimizareTraseu));
    rels.push(addAssoc(actorRutare, ucValidareDate));

    // Include: baza -> dependenta obligatorie
    // Creare Calatorie «include» -> Validare Date
    var incl1 = ucCreareCalatorie.Connectors.AddNew("include", "UseCase");
    incl1.SupplierID = ucValidareDate.ElementID;
    incl1.Stereotype = "include";
    incl1.Update();
    rels.push(incl1);

    // Extend: extensie optionala -> baza
    // Planificare AI «extend» -> Creare Calatorie
    var ext1 = ucPlanificareAI.Connectors.AddNew("extend", "UseCase");
    ext1.SupplierID = ucCreareCalatorie.ElementID;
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
    Session.Prompt("UC-2 Planificare Calatorie creata!", promptOK);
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
