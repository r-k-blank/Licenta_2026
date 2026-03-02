!INC Local Scripts.EAConstants-JScript

/*
 * CMP-2 Diagrama de Componente - Backend NestJS
 * Descrie modulele backend: Autentificare, Utilizatori, Postari, Calatorii, Chat, AI, Notificari, Prisma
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
    Session.Output("CMP-2 COMPONENTE - Backend NestJS");
    Session.Output("========================================");

    var START_X = 50;
    var START_Y = 50;
    var COMP_W = 220;
    var COMP_H = 90;
    var SPACING_X = 280;
    var SPACING_Y = 150;

    // ========== COMPONENTE ==========

    var compAuth = thePackage.Elements.AddNew("ModulAutentificare", "Component");
    compAuth.Update();
    addInterface(compAuth, "IAutentificare");

    var compUsers = thePackage.Elements.AddNew("ModulUtilizatori", "Component");
    compUsers.Update();
    addInterface(compUsers, "IProfilUtilizator");

    var compPosts = thePackage.Elements.AddNew("ModulPostari", "Component");
    compPosts.Update();
    addInterface(compPosts, "IFluxPostari");

    var compTrips = thePackage.Elements.AddNew("ModulCalatorii", "Component");
    compTrips.Update();
    addInterface(compTrips, "ICalatorii");

    var compChat = thePackage.Elements.AddNew("ModulChat", "Component");
    compChat.Update();
    addInterface(compChat, "IConversatii");

    var compAI = thePackage.Elements.AddNew("ModulAI", "Component");
    compAI.Update();
    addInterface(compAI, "IChatAI");

    var compNotif = thePackage.Elements.AddNew("ModulNotificari", "Component");
    compNotif.Update();
    addInterface(compNotif, "INotificari");

    var compPrisma = thePackage.Elements.AddNew("ServiciuPrisma", "Component");
    compPrisma.Update();
    addInterface(compPrisma, "IConexiuneBD");

    thePackage.Elements.Refresh();

    // ========== DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("Diagrama de Componente - Backend NestJS", "Component");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ========== POZITIONARE ==========
    // Randul 1: Auth, Utilizatori, Postari
    placeDiagramObject(diagram, compAuth, START_X, START_Y, COMP_W, COMP_H, 1);
    placeDiagramObject(diagram, compUsers, START_X + SPACING_X, START_Y, COMP_W, COMP_H, 2);
    placeDiagramObject(diagram, compPosts, START_X + SPACING_X * 2, START_Y, COMP_W, COMP_H, 3);

    // Randul 2: Calatorii, Chat, AI
    var y2 = START_Y + SPACING_Y;
    placeDiagramObject(diagram, compTrips, START_X, y2, COMP_W, COMP_H, 4);
    placeDiagramObject(diagram, compChat, START_X + SPACING_X, y2, COMP_W, COMP_H, 5);
    placeDiagramObject(diagram, compAI, START_X + SPACING_X * 2, y2, COMP_W, COMP_H, 6);

    // Randul 3: Notificari, Prisma (centrate)
    var y3 = y2 + SPACING_Y;
    placeDiagramObject(diagram, compNotif, START_X + SPACING_X * 0.5, y3, COMP_W, COMP_H, 7);
    placeDiagramObject(diagram, compPrisma, START_X + SPACING_X * 1.5, y3, COMP_W, COMP_H, 8);

    diagram.DiagramObjects.Refresh();

    // ========== RELATII ==========
    var rels = [];
    // Module -> ServiciuPrisma ("acceseaza")
    rels.push(addDep(compAuth, compPrisma, "acceseaza"));
    rels.push(addDep(compUsers, compPrisma, "acceseaza"));
    rels.push(addDep(compPosts, compPrisma, "acceseaza"));
    rels.push(addDep(compTrips, compPrisma, "acceseaza"));
    rels.push(addDep(compChat, compPrisma, "acceseaza"));
    rels.push(addDep(compAI, compPrisma, "acceseaza"));

    // Module -> ModulNotificari ("notifica")
    rels.push(addDep(compPosts, compNotif, "notifica"));
    rels.push(addDep(compChat, compNotif, "notifica"));
    rels.push(addDep(compUsers, compNotif, "notifica"));

    for (var i = 0; i < rels.length; i++) {
        addDiagramLink(diagram, rels[i]);
    }

    diagram.DiagramLinks.Refresh();
    Repository.ReloadDiagram(diagram.DiagramID);

    Session.Output("========================================");
    Session.Output("DIAGRAMA CREATA CU SUCCES!");
    Session.Output("Componente: 8 | Relatii: " + rels.length);
    Session.Output("========================================");
    Session.Prompt("Diagrama de Componente - Backend NestJS creata!", promptOK);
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
