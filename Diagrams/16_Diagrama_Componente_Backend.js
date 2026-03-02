!INC Local Scripts.EAConstants-JScript

/*
 * CMP-1 Diagrama de Componente - Frontend Flutter
 * Descrie modulele aplicatiei mobile: Autentificare, Social, Calatorii, Descopera, Chat, ServiciiCore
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
    Session.Output("CMP-1 COMPONENTE - Frontend Flutter");
    Session.Output("========================================");

    var START_X = 50;
    var START_Y = 50;
    var COMP_W = 220;
    var COMP_H = 100;
    var SPACING_X = 280;
    var SPACING_Y = 160;

    // ========== COMPONENTE ==========

    var compAuth = thePackage.Elements.AddNew("ModulAutentificare", "Component");
    compAuth.Update();
    addInterface(compAuth, "IAutentificare");
    addInterface(compAuth, "IInregistrare");

    var compSocial = thePackage.Elements.AddNew("ModulSocial", "Component");
    compSocial.Update();
    addInterface(compSocial, "IPostari");
    addInterface(compSocial, "IUrmarire");

    var compTrips = thePackage.Elements.AddNew("ModulCalatorii", "Component");
    compTrips.Update();
    addInterface(compTrips, "ICalatorii");
    addInterface(compTrips, "IPlanificareAI");

    var compDiscover = thePackage.Elements.AddNew("ModulDescopera", "Component");
    compDiscover.Update();
    addInterface(compDiscover, "IHarta");
    addInterface(compDiscover, "ICautare");

    var compChat = thePackage.Elements.AddNew("ModulChat", "Component");
    compChat.Update();
    addInterface(compChat, "IConversatii");
    addInterface(compChat, "IMesaje");

    var compCore = thePackage.Elements.AddNew("ServiciiCore", "Component");
    compCore.Update();
    addInterface(compCore, "IConectivitate");
    addInterface(compCore, "INotificari");
    addInterface(compCore, "IRutare");

    thePackage.Elements.Refresh();

    // ========== DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("Diagrama de Componente - Frontend Flutter", "Component");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ========== POZITIONARE ==========
    // Randul 1: Auth, Social, Calatorii
    placeDiagramObject(diagram, compAuth, START_X, START_Y, COMP_W, COMP_H, 1);
    placeDiagramObject(diagram, compSocial, START_X + SPACING_X, START_Y, COMP_W, COMP_H, 2);
    placeDiagramObject(diagram, compTrips, START_X + SPACING_X * 2, START_Y, COMP_W, COMP_H, 3);

    // Randul 2: Descopera, Chat
    var y2 = START_Y + SPACING_Y;
    placeDiagramObject(diagram, compDiscover, START_X, y2, COMP_W, COMP_H, 4);
    placeDiagramObject(diagram, compChat, START_X + SPACING_X, y2, COMP_W, COMP_H, 5);

    // Randul 3: ServiciiCore (centrat)
    var y3 = y2 + SPACING_Y;
    placeDiagramObject(diagram, compCore, START_X + SPACING_X, y3, COMP_W, COMP_H, 6);

    diagram.DiagramObjects.Refresh();

    // ========== RELATII ==========
    var rels = [];
    rels.push(addDep(compAuth, compCore, "utilizeaza"));
    rels.push(addDep(compSocial, compCore, "utilizeaza"));
    rels.push(addDep(compTrips, compCore, "utilizeaza"));
    rels.push(addDep(compDiscover, compCore, "utilizeaza"));
    rels.push(addDep(compChat, compCore, "utilizeaza"));

    for (var i = 0; i < rels.length; i++) {
        addDiagramLink(diagram, rels[i]);
    }

    diagram.DiagramLinks.Refresh();
    Repository.ReloadDiagram(diagram.DiagramID);

    Session.Output("========================================");
    Session.Output("DIAGRAMA CREATA CU SUCCES!");
    Session.Output("Componente: 6 | Relatii: " + rels.length);
    Session.Output("========================================");
    Session.Prompt("Diagrama de Componente - Frontend Flutter creata!", promptOK);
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
