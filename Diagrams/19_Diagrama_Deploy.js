!INC Local Scripts.EAConstants-JScript

/*
 * DEP-1 Diagrama de Deployment - ATLAS
 *
 * Stil conform exemplu:
 *   Stanga: nod dispozitiv cu artefacte + relatii interne
 *   Dreapta: noduri server separate, fiecare cu <<service>> inauntru
 *   Linii: <<protocol>> + descriere functionala
 *
 * Layout:
 *   Telefon Mobil (stanga)          Server Backend (dreapta sus)
 *     ATLAS APK                       NestJS API
 *       |stocheaza  |salveaza         PostgreSQL + PostGIS
 *     SQLite     SharedPrefs          Redis Cache
 *       |porneste   |trimite
 *     GPS Fundal  Notificari        Server Stocare (MinIO)
 *                                   Server Harti (TileServer + OSRM)
 *                                   Server Notificari (ntfy)
 *                                   Server Ollama (Llama3)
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
    Session.Output("DEP-1 DIAGRAMA DE DEPLOYMENT - ATLAS");
    Session.Output("========================================");

    // ================================================================
    //  STANGA: TELEFON MOBIL (nod mare cu artefacte inauntru)
    // ================================================================
    var nodeMobile = thePackage.Elements.AddNew("Telefon Mobil", "Node");
    nodeMobile.Update();

    var artAPK = nodeMobile.EmbeddedElements.AddNew("ATLAS APK", "Artifact");
    artAPK.Update();

    var artSQLite = nodeMobile.EmbeddedElements.AddNew("SQLite Database", "Artifact");
    artSQLite.Update();

    var artPrefs = nodeMobile.EmbeddedElements.AddNew("SharedPreferences", "Artifact");
    artPrefs.Update();

    var artGPS = nodeMobile.EmbeddedElements.AddNew("Serviciu GPS Fundal", "Artifact");
    artGPS.Update();

    var artNotif = nodeMobile.EmbeddedElements.AddNew("Serviciu Notificari", "Artifact");
    artNotif.Update();

    // Relatii interne in dispozitiv
    var relStore = artAPK.Connectors.AddNew("stocheaza date local", "Dependency");
    relStore.SupplierID = artSQLite.ElementID;
    relStore.Update();

    var relPrefs = artAPK.Connectors.AddNew("salveaza setari", "Dependency");
    relPrefs.SupplierID = artPrefs.ElementID;
    relPrefs.Update();

    var relGPS = artSQLite.Connectors.AddNew("porneste", "Dependency");
    relGPS.SupplierID = artGPS.ElementID;
    relGPS.Update();

    var relNotifInt = artPrefs.Connectors.AddNew("trimite", "Dependency");
    relNotifInt.SupplierID = artNotif.ElementID;
    relNotifInt.Update();

    // ================================================================
    //  DREAPTA: SERVERE (fiecare nod cu <<service>> inauntru)
    // ================================================================

    // Server Backend
    var nodeBackend = thePackage.Elements.AddNew("Server Backend", "Node");
    nodeBackend.Update();
    var svcNest = nodeBackend.EmbeddedElements.AddNew("NestJS API", "Artifact");
    svcNest.Stereotype = "service";
    svcNest.Update();
    var svcDB = nodeBackend.EmbeddedElements.AddNew("PostgreSQL + PostGIS", "Artifact");
    svcDB.Stereotype = "service";
    svcDB.Update();
    var svcRedis = nodeBackend.EmbeddedElements.AddNew("Redis Cache", "Artifact");
    svcRedis.Stereotype = "service";
    svcRedis.Update();

    // Server Stocare
    var nodeStorage = thePackage.Elements.AddNew("Server Stocare", "Node");
    nodeStorage.Update();
    var svcMinio = nodeStorage.EmbeddedElements.AddNew("MinIO S3", "Artifact");
    svcMinio.Stereotype = "service";
    svcMinio.Update();

    // Server Harti
    var nodeMaps = thePackage.Elements.AddNew("Server Harti", "Node");
    nodeMaps.Update();
    var svcTiles = nodeMaps.EmbeddedElements.AddNew("TileServer GL", "Artifact");
    svcTiles.Stereotype = "service";
    svcTiles.Update();
    var svcOSRM = nodeMaps.EmbeddedElements.AddNew("OSRM Routing", "Artifact");
    svcOSRM.Stereotype = "service";
    svcOSRM.Update();

    // Server Notificari
    var nodeNtfy = thePackage.Elements.AddNew("Server Notificari", "Node");
    nodeNtfy.Update();
    var svcNtfy = nodeNtfy.EmbeddedElements.AddNew("ntfy Push Service", "Artifact");
    svcNtfy.Stereotype = "service";
    svcNtfy.Update();

    // Server Ollama
    var nodeOllama = thePackage.Elements.AddNew("Server Ollama", "Node");
    nodeOllama.Update();
    var svcOllama = nodeOllama.EmbeddedElements.AddNew("Ollama Llama3 API", "Artifact");
    svcOllama.Stereotype = "service";
    svcOllama.Update();

    thePackage.Elements.Refresh();

    // ================================================================
    //  DIAGRAMA
    // ================================================================
    var diagram = thePackage.Diagrams.AddNew("DEP - Arhitectura Sistemului ATLAS", "Deployment");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ================================================================
    //  POZITIONARE
    // ================================================================
    // Stanga: Telefon Mobil (mare, cu artefacte)
    place(diagram, nodeMobile, 30, 30, 380, 520, 1);
    place(diagram, artAPK, 100, 70, 220, 60, 2);
    place(diagram, artSQLite, 50, 180, 160, 50, 3);
    place(diagram, artPrefs, 230, 180, 160, 50, 4);
    place(diagram, artGPS, 50, 310, 160, 60, 5);
    place(diagram, artNotif, 230, 310, 160, 60, 6);

    // Dreapta: Servere stivuite vertical
    var srvX = 520;
    var srvW = 340;

    // Server Backend (3 servicii)
    place(diagram, nodeBackend, srvX, 30, srvW, 170, 7);
    place(diagram, svcNest, srvX + 20, 55, srvW - 40, 40, 8);
    place(diagram, svcDB, srvX + 20, 105, 140, 40, 9);
    place(diagram, svcRedis, srvX + 180, 105, 140, 40, 10);

    // Server Stocare
    place(diagram, nodeStorage, srvX, 220, srvW, 90, 11);
    place(diagram, svcMinio, srvX + 20, 245, srvW - 40, 40, 12);

    // Server Harti (2 servicii)
    place(diagram, nodeMaps, srvX, 330, srvW, 120, 13);
    place(diagram, svcTiles, srvX + 20, 355, 140, 40, 14);
    place(diagram, svcOSRM, srvX + 180, 355, 140, 40, 15);

    // Server Notificari
    place(diagram, nodeNtfy, srvX, 470, srvW, 90, 16);
    place(diagram, svcNtfy, srvX + 20, 495, srvW - 40, 40, 17);

    // Server Ollama
    place(diagram, nodeOllama, srvX, 580, srvW, 90, 18);
    place(diagram, svcOllama, srvX + 20, 605, srvW - 40, 40, 19);

    diagram.DiagramObjects.Refresh();

    // ================================================================
    //  COMUNICARI (cu <<protocol>> + descriere functionala)
    // ================================================================
    var rels = [];
    var intRels = [relStore, relPrefs, relGPS, relNotifInt];

    // Mobil -> Backend
    var r1 = nodeMobile.Connectors.AddNew("", "CommunicationPath");
    r1.SupplierID = nodeBackend.ElementID;
    r1.Stereotype = "HTTP/REST";
    r1.Name = "Autentificare, Date si WebSocket Chat";
    r1.Update();
    rels.push(r1);

    // Mobil -> Stocare
    var r2 = nodeMobile.Connectors.AddNew("", "CommunicationPath");
    r2.SupplierID = nodeStorage.ElementID;
    r2.Stereotype = "HTTP";
    r2.Name = "Incarcare si Descarcare Imagini";
    r2.Update();
    rels.push(r2);

    // Mobil -> Harti
    var r3 = nodeMobile.Connectors.AddNew("", "CommunicationPath");
    r3.SupplierID = nodeMaps.ElementID;
    r3.Stereotype = "HTTP";
    r3.Name = "Tile-uri Harta si Rutare";
    r3.Update();
    rels.push(r3);

    // Mobil -> Notificari
    var r4 = nodeMobile.Connectors.AddNew("", "CommunicationPath");
    r4.SupplierID = nodeNtfy.ElementID;
    r4.Stereotype = "SSE";
    r4.Name = "Notificari Push";
    r4.Update();
    rels.push(r4);

    // Mobil -> Ollama
    var r5 = nodeMobile.Connectors.AddNew("", "CommunicationPath");
    r5.SupplierID = nodeOllama.ElementID;
    r5.Stereotype = "HTTP/REST";
    r5.Name = "Mesaje AI si Generare Itinerarii";
    r5.Update();
    rels.push(r5);

    // Adauga toate pe diagrama
    for (var i = 0; i < rels.length; i++) {
        var dl = diagram.DiagramLinks.AddNew("", "");
        dl.ConnectorID = rels[i].ConnectorID;
        dl.Update();
    }
    for (var j = 0; j < intRels.length; j++) {
        var dl2 = diagram.DiagramLinks.AddNew("", "");
        dl2.ConnectorID = intRels[j].ConnectorID;
        dl2.Update();
    }

    diagram.DiagramLinks.Refresh();
    Repository.ReloadDiagram(diagram.DiagramID);

    Session.Output("========================================");
    Session.Output("DIAGRAMA CREATA CU SUCCES!");
    Session.Output("Dispozitiv mobil: 5 artefacte, 4 relatii interne");
    Session.Output("Servere: 5 noduri cu 8 servicii");
    Session.Output("Comunicari externe: " + rels.length);
    Session.Output("========================================");
    Session.Prompt("Diagrama de Deployment ATLAS creata!", promptOK);
}

function place(diagram, el, x, y, w, h, seq) {
    var pos = "l=" + x + ";r=" + (x + w) + ";t=" + y + ";b=" + (y + h) + ";";
    var d = diagram.DiagramObjects.AddNew(pos, "");
    d.ElementID = el.ElementID;
    d.Sequence = seq;
    d.Update();
}

main();
