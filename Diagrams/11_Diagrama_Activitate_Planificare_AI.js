!INC Local Scripts.EAConstants-JScript

/*
 * ACT-2 Diagrama de Activitate - Flux Live Trip (tracking GPS, online/offline, check-in)
 * Descrie fluxul: pornire calatorie activa -> urmarire GPS -> navigare -> check-in
 * Bazat pe: live_trip_screen.dart, connectivity_service.dart, trip_state_service.dart, routing_service.dart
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
    Session.Output("DIAGRAMA ACTIVITATE - Live Trip");
    Session.Output("========================================");

    var START_X = 300;
    var START_Y = 30;
    var NODE_W = 300;
    var NODE_H = 50;
    var SPACING_Y = 80;

    // ========== NODURI ==========

    var nodeStart = thePackage.Elements.AddNew("", "StateNode");
    nodeStart.Subtype = 100;
    nodeStart.Update();

    var act1 = thePackage.Elements.AddNew("Porneste calatoria activa", "Activity");
    act1.Update();

    var act2 = thePackage.Elements.AddNew("Activeaza urmarirea GPS", "Activity");
    act2.Update();

    var act3 = thePackage.Elements.AddNew("Calculeaza ruta catre activitate", "Activity");
    act3.Update();

    var dec1 = thePackage.Elements.AddNew("Este online?", "Decision");
    dec1.Update();

    var act4 = thePackage.Elements.AddNew("Foloseste ruta OSRM", "Activity");
    act4.Update();

    var act5 = thePackage.Elements.AddNew("Estimeaza ruta offline", "Activity");
    act5.Update();

    // Merge node - reconvergenta dupa online/offline
    var merge1 = thePackage.Elements.AddNew("", "MergeNode");
    merge1.Update();

    var act6 = thePackage.Elements.AddNew("Navigheaza catre activitate", "Activity");
    act6.Update();

    var dec2 = thePackage.Elements.AddNew("A ajuns la locatie?", "Decision");
    dec2.Update();

    var act7 = thePackage.Elements.AddNew("Inregistreaza check-in", "Activity");
    act7.Update();

    var act8 = thePackage.Elements.AddNew("Salveaza starea calatoriei", "Activity");
    act8.Update();

    var nodeEnd = thePackage.Elements.AddNew("", "StateNode");
    nodeEnd.Subtype = 101;
    nodeEnd.Update();

    thePackage.Elements.Refresh();

    // ========== DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("ACT-2 Diagrama de Activitate - Live Trip", "Activity");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ========== POZITIONARE ==========
    var y = START_Y;
    placeDiagramObject(diagram, nodeStart, START_X + 130, y, 30, 30, 1);
    y += 60;
    placeDiagramObject(diagram, act1, START_X, y, NODE_W, NODE_H, 2);
    y += SPACING_Y;
    placeDiagramObject(diagram, act2, START_X, y, NODE_W, NODE_H, 3);
    y += SPACING_Y;
    placeDiagramObject(diagram, act3, START_X, y, NODE_W, NODE_H, 4);
    y += SPACING_Y;
    placeDiagramObject(diagram, dec1, START_X + 120, y, 60, 40, 5);

    // Ramura offline (dreapta)
    placeDiagramObject(diagram, act4, START_X - 200, y - 20, NODE_W, NODE_H, 6);
    placeDiagramObject(diagram, act5, START_X + 380, y - 20, NODE_W, NODE_H, 7);

    y += SPACING_Y;
    placeDiagramObject(diagram, merge1, START_X + 120, y, 60, 40, 8);
    y += SPACING_Y;
    placeDiagramObject(diagram, act6, START_X, y, NODE_W, NODE_H, 9);
    y += SPACING_Y;
    placeDiagramObject(diagram, dec2, START_X + 120, y, 60, 40, 10);
    y += SPACING_Y;
    placeDiagramObject(diagram, act7, START_X, y, NODE_W, NODE_H, 11);
    y += SPACING_Y;
    placeDiagramObject(diagram, act8, START_X, y, NODE_W, NODE_H, 12);
    y += SPACING_Y;
    placeDiagramObject(diagram, nodeEnd, START_X + 130, y, 30, 30, 13);

    diagram.DiagramObjects.Refresh();

    // ========== FLUXURI (CONTROL FLOW) ==========
    var rels = [];
    rels.push(addFlow(nodeStart, act1, ""));
    rels.push(addFlow(act1, act2, ""));
    rels.push(addFlow(act2, act3, ""));
    rels.push(addFlow(act3, dec1, ""));
    rels.push(addFlow(dec1, act4, "[Da]"));
    rels.push(addFlow(dec1, act5, "[Nu]"));
    rels.push(addFlow(act4, merge1, ""));
    rels.push(addFlow(act5, merge1, ""));
    rels.push(addFlow(merge1, act6, ""));
    rels.push(addFlow(act6, dec2, ""));
    rels.push(addFlow(dec2, act6, "[Nu]"));
    rels.push(addFlow(dec2, act7, "[Da]"));
    rels.push(addFlow(act7, act8, ""));
    rels.push(addFlow(act8, nodeEnd, ""));

    for (var i = 0; i < rels.length; i++) {
        addDiagramLink(diagram, rels[i]);
    }

    diagram.DiagramLinks.Refresh();
    Repository.ReloadDiagram(diagram.DiagramID);

    Session.Output("========================================");
    Session.Output("DIAGRAMA CREATA CU SUCCES!");
    Session.Output("Actiuni: 8 | Decizii: 2 | Merge: 1");
    Session.Output("========================================");
    Session.Prompt("ACT-2 Diagrama de Activitate - Live Trip creata!", promptOK);
}

function addFlow(source, target, guard) {
    var conn = source.Connectors.AddNew("", "ControlFlow");
    conn.SupplierID = target.ElementID;
    if (guard != "") {
        conn.TransitionGuard = guard;
    }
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
