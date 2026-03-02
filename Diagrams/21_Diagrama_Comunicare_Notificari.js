!INC Local Scripts.EAConstants-JScript

/*
 * COL-1: Diagrama de Colaborare – Descoperire locatii si lista de dorinte
 * Aplicatia ATLAS – organizarea structurala a obiectelor in fluxul de descoperire
 *
 * Obiect modelat: colaborarea dintre componente cand utilizatorul cauta locatii pe harta
 *                 si adauga un loc in lista de dorinte (wishlist)
 * Surse reale din cod:
 *   - discover_screen.dart     → _triggerMapUpdate(), _showItemDetails()
 *   - discover_bloc.dart       → _onMapIdle() → mapRepository.getMapItems()
 *   - places_api_service.dart  → GET /places/search?lat=&lon=&radius=
 *   - trip_api_service.dart    → POST /trips/wishlist/items
 *   - places.controller.ts     → search(lat, lon, radius, q)
 *   - trip.controller.ts       → addToWishlist()
 *   - trip.service.ts          → prisma.wishlistItem.upsert()
 *
 * Reguli prof. Sava N. (Diagrama de Colaborare):
 *   - Accentul pe organizarea structurala a obiectelor
 *   - Mesajele se numeroteaza (tehnica de numerotare: 1:, 2:, 3:...)
 *   - Desenare similara cu diagrama obiectelor
 *   - Sageti intre obiecte cu etichete numerotate
 *   - Se pot vizualiza conditii, iteratii, valori returnate
 *
 * Obiecte: utilizator, ecranDescopera, sistem, server, bazaDeDate
 * Mesaje: 7 (numerotate)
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
    Session.Output("COL-1: Descoperire locatii + lista dorinte");
    Session.Output("========================================");

    var START_X = 50;
    var START_Y = 50;
    var OBJ_W = 220;
    var OBJ_H = 60;

    // ========== OBIECTE (5) ==========
    // Regula: notatie obiect = numeInstanta : NumeClasa

    // utilizator – actorul care exploreaza harta
    var objUtilizator = thePackage.Elements.AddNew("utilizator : Utilizator", "Object");
    objUtilizator.Update();

    // ecranDescopera – interfata cu harta interactiva (DiscoverScreen)
    var objEcran = thePackage.Elements.AddNew("ecranDescopera : EcranDescopera", "Object");
    objEcran.Update();

    // sistem – BLoC + Repository + ApiService (partea client abstractizata)
    var objSistem = thePackage.Elements.AddNew("sistem : Sistem", "Object");
    objSistem.Update();

    // server – backend NestJS (PlacesController + TripController)
    var objServer = thePackage.Elements.AddNew("server : Server", "Object");
    objServer.Update();

    // bazaDeDate – PostgreSQL + PostGIS (cautare spatiala)
    var objBD = thePackage.Elements.AddNew("bazaDeDate : BazaDeDate", "Object");
    objBD.Update();

    thePackage.Elements.Refresh();
    Session.Output("✓ Create 5 obiecte");

    // ========== DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("COL-1 Descoperire locatii + lista dorinte", "Collaboration");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ========== POZITIONARE (organizare structurala) ==========
    // Layout: Utilizator stanga, EcranDescopera centru-sus,
    //         Sistem centru, Server dreapta, BazaDeDate dreapta-jos

    // Utilizator – stanga
    placeDiagramObject(diagram, objUtilizator, START_X, START_Y + 120, OBJ_W, OBJ_H, 1);

    // EcranDescopera – centru sus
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

    // 1. Utilizator → EcranDescopera: utilizatorul cauta locatii pe harta
    rels.push(addMsg(objUtilizator, objEcran, "1: cautaLocatii(interogare)"));

    // 2. EcranDescopera → Sistem: trimite coordonatele camerei hartii
    rels.push(addMsg(objEcran, objSistem, "2: incarcaLocatiiHarta(lat, lon, raza)"));

    // 3. Sistem → Server: cerere HTTP GET catre backend
    rels.push(addMsg(objSistem, objServer, "3: GET /places/search(lat, lon, raza)"));

    // 4. Server → BazaDeDate: cautare spatiala PostGIS
    rels.push(addMsg(objServer, objBD, "4: cautaLocuriInApropriere()"));

    // 5. Server → Sistem: returneaza locatiile gasite
    rels.push(addMsg(objServer, objSistem, "5: locatiiGasite"));

    // 6. Utilizator → EcranDescopera: adauga un loc in lista de dorinte
    rels.push(addMsg(objUtilizator, objEcran, "6: adaugaLaListaDorinte(locatie)"));

    // 7. Sistem → Server: salveaza in wishlist prin API
    rels.push(addMsg(objSistem, objServer, "7: POST /trips/wishlist/items"));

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
    Session.Prompt("COL-1 Descoperire locatii + lista dorinte creata!", promptOK);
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
