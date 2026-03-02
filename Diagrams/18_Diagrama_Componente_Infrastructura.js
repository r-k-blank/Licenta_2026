!INC Local Scripts.EAConstants-JScript

/*
 * CMP-3 Diagrama de Componente - Infrastructura
 * Descrie serviciile infrastructurii: Backend, PostgreSQL, MinIO, Redis, OSRM, TileServer, ntfy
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
    Session.Output("CMP-3 COMPONENTE - Infrastructura");
    Session.Output("========================================");

    var START_X = 50;
    var START_Y = 50;
    var COMP_W = 220;
    var COMP_H = 90;
    var SPACING_X = 280;
    var SPACING_Y = 150;

    // ========== COMPONENTE ==========

    var compBackend = thePackage.Elements.AddNew("ServerBackend", "Component");
    compBackend.Update();
    addInterface(compBackend, "IAPI");
    addInterface(compBackend, "IWebSocket");

    var compDB = thePackage.Elements.AddNew("BazaDeDate", "Component");
    compDB.Update();
    addInterface(compDB, "IConexiuneSQL");

    var compS3 = thePackage.Elements.AddNew("StocareS3", "Component");
    compS3.Update();
    addInterface(compS3, "IStocareObiecte");

    var compRedis = thePackage.Elements.AddNew("CacheRedis", "Component");
    compRedis.Update();
    addInterface(compRedis, "ICache");

    var compOSRM = thePackage.Elements.AddNew("ServiciuRutare", "Component");
    compOSRM.Update();
    addInterface(compOSRM, "IRute");

    var compTiles = thePackage.Elements.AddNew("ServerHarti", "Component");
    compTiles.Update();
    addInterface(compTiles, "IHartiVectoriale");

    var compNtfy = thePackage.Elements.AddNew("ServiciuNotificari", "Component");
    compNtfy.Update();
    addInterface(compNtfy, "INotificariPush");

    thePackage.Elements.Refresh();

    // ========== DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("Diagrama de Componente - Infrastructura", "Component");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ========== POZITIONARE ==========
    // Randul 1: ServerBackend (centrat)
    placeDiagramObject(diagram, compBackend, START_X + SPACING_X, START_Y, COMP_W, COMP_H, 1);

    // Randul 2: BD, Stocare, Cache
    var y2 = START_Y + SPACING_Y;
    placeDiagramObject(diagram, compDB, START_X, y2, COMP_W, COMP_H, 2);
    placeDiagramObject(diagram, compS3, START_X + SPACING_X, y2, COMP_W, COMP_H, 3);
    placeDiagramObject(diagram, compRedis, START_X + SPACING_X * 2, y2, COMP_W, COMP_H, 4);

    // Randul 3: Rutare, Harti, Notificari
    var y3 = y2 + SPACING_Y;
    placeDiagramObject(diagram, compOSRM, START_X, y3, COMP_W, COMP_H, 5);
    placeDiagramObject(diagram, compTiles, START_X + SPACING_X, y3, COMP_W, COMP_H, 6);
    placeDiagramObject(diagram, compNtfy, START_X + SPACING_X * 2, y3, COMP_W, COMP_H, 7);

    diagram.DiagramObjects.Refresh();

    // ========== RELATII ==========
    var rels = [];
    rels.push(addDep(compBackend, compDB, "utilizeaza"));
    rels.push(addDep(compBackend, compS3, "utilizeaza"));
    rels.push(addDep(compBackend, compRedis, "utilizeaza"));
    rels.push(addDep(compBackend, compOSRM, "utilizeaza"));
    rels.push(addDep(compBackend, compTiles, "utilizeaza"));
    rels.push(addDep(compBackend, compNtfy, "utilizeaza"));

    for (var i = 0; i < rels.length; i++) {
        addDiagramLink(diagram, rels[i]);
    }

    diagram.DiagramLinks.Refresh();
    Repository.ReloadDiagram(diagram.DiagramID);

    Session.Output("========================================");
    Session.Output("DIAGRAMA CREATA CU SUCCES!");
    Session.Output("Componente: 7 | Relatii: " + rels.length);
    Session.Output("========================================");
    Session.Prompt("Diagrama de Componente - Infrastructura creata!", promptOK);
}

function addInterface(comp, name) {
    var iface = comp.EmbeddedElements.AddNew(name, "ProvidedInterface");
    iface.Update();
}

function addDep(source, target, label) {
    var conn = source.Connectors.AddNew(label, "Dependency");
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
