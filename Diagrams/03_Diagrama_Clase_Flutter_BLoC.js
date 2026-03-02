!INC Local Scripts.EAConstants-JScript

/*
 * CLS-3 Diagrama de Clase – Model comunicare (Chat, Notificari, Dispozitive)
 * Aplicatia ATLAS – structura statica a modulului de comunicare:
 * Utilizator, Conversatie, Mesaj, Notificare, TokenDispozitiv
 * + interfata IServiciuNotificari conectata prin Realizare
 *
 * Relatii:
 *   Utilizator —[participa]—> Conversatie         (Asociere, 1 la 0..*)
 *   Conversatie ◆—[contine]—> Mesaj               (Compozitie, 1 la 0..*)
 *   Utilizator —[primeste]—> Notificare           (Asociere, 1 la 0..*)
 *   Utilizator ◆—[inregistreaza]—> TokenDispozitiv (Compozitie, 1 la 0..*)
 *   ServiciuNotificari ---|> IServiciuNotificari    (Realizare)
 *   ServiciuNotificari - -> Notificare             (Dependenta "gestioneaza")
 *   ServiciuNotificari - -> TokenDispozitiv        (Dependenta "utilizeaza")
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
    Session.Output("CLS-3 Model comunicare (chat + notificari)");
    Session.Output("========================================");

    // ========== PARAMETRI DE LAYOUT ==========
    var START_X = 50;
    var START_Y = 50;
    var CLASS_W = 250;
    var CLASS_H = 200;
    var SPACING_X = 310;
    var SPACING_Y = 280;

    // ========== CREAZA CLASELE ==========

    // 1. Utilizator – persoana care comunica si primeste notificari
    var clsUser = thePackage.Elements.AddNew("Utilizator", "Class");
    clsUser.Update();
    addAttr(clsUser, "email", "String");
    addAttr(clsUser, "numeUtilizator", "String");
    addAttr(clsUser, "avatar", "String");
    addMethod(clsUser, "trimiteMesaj", "Mesaj");
    addMethod(clsUser, "inregistreazaDispozitiv", "void");
    clsUser.Update();

    // 2. Conversatie – canal de comunicare directa intre doi utilizatori
    var clsConv = thePackage.Elements.AddNew("Conversatie", "Class");
    clsConv.Update();
    addAttr(clsConv, "participant1Id", "String");
    addAttr(clsConv, "participant2Id", "String");
    addAttr(clsConv, "ultimMesajLa", "DateTime");
    addAttr(clsConv, "previzualizare", "String");
    addMethod(clsConv, "adaugaMesaj", "void");
    clsConv.Update();

    // 3. Mesaj – un mesaj individual trimis in cadrul unei conversatii
    var clsMsg = thePackage.Elements.AddNew("Mesaj", "Class");
    clsMsg.Update();
    addAttr(clsMsg, "continut", "String");
    addAttr(clsMsg, "tip", "String");
    addAttr(clsMsg, "expeditorId", "String");
    addAttr(clsMsg, "citit", "Boolean");
    addAttr(clsMsg, "urlImagine", "String");
    addAttr(clsMsg, "latitudine", "Float");
    clsMsg.Update();

    // 4. Notificare – alerta trimisa utilizatorului (like, comentariu, follow, mesaj)
    var clsNotif = thePackage.Elements.AddNew("Notificare", "Class");
    clsNotif.Update();
    addAttr(clsNotif, "tip", "String");
    addAttr(clsNotif, "mesaj", "String");
    addAttr(clsNotif, "delaId", "String");
    addAttr(clsNotif, "delaNume", "String");
    addAttr(clsNotif, "citita", "Boolean");
    addAttr(clsNotif, "status", "String");
    clsNotif.Update();

    // 5. TokenDispozitiv – token pentru notificari push (FCM/APNs)
    var clsToken = thePackage.Elements.AddNew("TokenDispozitiv", "Class");
    clsToken.Update();
    addAttr(clsToken, "token", "String");
    addAttr(clsToken, "platforma", "String");
    addAttr(clsToken, "esteActiv", "Boolean");
    clsToken.Update();

    // 6. IServiciuNotificari – interfata pentru serviciul de notificari
    //    Regula prof. Sava N.: interfata incepe cu "I"
    var clsINotif = thePackage.Elements.AddNew("IServiciuNotificari", "Interface");
    clsINotif.Update();
    addMethod(clsINotif, "trimiteNotificare", "void");
    addMethod(clsINotif, "trimitePush", "void");
    addMethod(clsINotif, "marcheazaCitita", "void");
    clsINotif.Update();

    // 7. ServiciuNotificari – clasa care implementeaza interfata
    var clsSvcNotif = thePackage.Elements.AddNew("ServiciuNotificari", "Class");
    clsSvcNotif.Update();
    addMethod(clsSvcNotif, "trimiteNotificare", "void");
    addMethod(clsSvcNotif, "trimitePush", "void");
    addMethod(clsSvcNotif, "marcheazaCitita", "void");
    addMethod(clsSvcNotif, "trimitePrinNtfy", "void");
    clsSvcNotif.Update();

    thePackage.Elements.Refresh();
    Session.Output("✓ Create 7 elemente (5 clase + 1 interfata + 1 clasa implementare)");

    // ========== CREAZA DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("CLS-3 Model comunicare (chat + notificari)", "Logical");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ========== POZITIONARE PE DIAGRAMA ==========
    // Randul 1: Utilizator (stanga), Conversatie (centru), Mesaj (dreapta)
    placeDiagramObject(diagram, clsUser, START_X, START_Y, CLASS_W, CLASS_H, 1);
    placeDiagramObject(diagram, clsConv, START_X + SPACING_X, START_Y, CLASS_W, CLASS_H, 2);
    placeDiagramObject(diagram, clsMsg, START_X + SPACING_X * 2, START_Y, CLASS_W, 190, 3);

    // Randul 2: Notificare (stanga), TokenDispozitiv (centru)
    placeDiagramObject(diagram, clsNotif, START_X, START_Y + SPACING_Y, CLASS_W, 200, 4);
    placeDiagramObject(diagram, clsToken, START_X + SPACING_X, START_Y + SPACING_Y, CLASS_W, 150, 5);

    // Randul 2 (dreapta): IServiciuNotificari (interfata)
    placeDiagramObject(diagram, clsINotif, START_X + SPACING_X * 2, START_Y + SPACING_Y, CLASS_W, 160, 6);

    // Randul 3: ServiciuNotificari (sub interfata, pentru Realizare)
    placeDiagramObject(diagram, clsSvcNotif, START_X + SPACING_X * 2, START_Y + SPACING_Y * 2, CLASS_W, 180, 7);

    diagram.DiagramObjects.Refresh();

    // ========== RELATII ==========

    // 1. Utilizator → Conversatie: Asociere "participa" (1 la 0..*)
    //    Un utilizator participa in zero sau mai multe conversatii
    var rel1 = addConnector(clsUser, clsConv, "participa", "Association", "", "0..*");
    addDiagramLink(diagram, rel1);

    // 2. Conversatie ◆→ Mesaj: Compozitie "contine" (1 la 0..*)
    //    Mesajele NU pot exista fara conversatie (Cascade delete in Prisma)
    var rel2 = addComposition(clsConv, clsMsg, "contine", "", "0..*");
    addDiagramLink(diagram, rel2);

    // 3. Utilizator → Notificare: Asociere "primeste" (1 la 0..*)
    //    Un utilizator primeste zero sau mai multe notificari
    var rel3 = addConnector(clsUser, clsNotif, "primeste", "Association", "", "0..*");
    addDiagramLink(diagram, rel3);

    // 4. Utilizator ◆→ TokenDispozitiv: Compozitie "inregistreaza" (1 la 0..*)
    //    Token-ul NU poate exista fara utilizator (Cascade delete)
    var rel4 = addComposition(clsUser, clsToken, "inregistreaza", "", "0..*");
    addDiagramLink(diagram, rel4);

    // 5. ServiciuNotificari → IServiciuNotificari: Realizare
    //    Regula prof. Sava N.: Realizarea conecteaza Clasa cu Interfata
    var rel5 = clsSvcNotif.Connectors.AddNew("", "Realisation");
    rel5.SupplierID = clsINotif.ElementID;
    rel5.Update();
    addDiagramLink(diagram, rel5);

    // 6. ServiciuNotificari → Notificare: Dependenta "gestioneaza"
    //    Serviciul depinde de clasa Notificare pentru a crea si trimite notificari
    var rel6 = addDependency(clsSvcNotif, clsNotif, "gestioneaza");
    addDiagramLink(diagram, rel6);

    // 7. ServiciuNotificari → TokenDispozitiv: Dependenta "utilizeaza"
    //    Serviciul utilizeaza token-urile pentru a trimite push notifications
    var rel7 = addDependency(clsSvcNotif, clsToken, "utilizeaza");
    addDiagramLink(diagram, rel7);

    diagram.DiagramLinks.Refresh();

    // ========== FINALIZARE ==========
    Repository.ReloadDiagram(diagram.DiagramID);

    Session.Output("========================================");
    Session.Output("DIAGRAMA CREATA CU SUCCES!");
    Session.Output("========================================");
    Session.Output("Elemente: 7 (5 clase + 1 interfata + 1 implementare)");
    Session.Output("Relatii: 7");
    Session.Output("  Compozitii: 2 (Mesaj, TokenDispozitiv)");
    Session.Output("  Asocieri: 2 (participa, primeste)");
    Session.Output("  Realizare: 1 (ServiciuNotificari → IServiciuNotificari)");
    Session.Output("  Dependente: 2 (gestioneaza, utilizeaza)");
    Session.Prompt("CLS-3 Model comunicare creata!", promptOK);
}

// ========== FUNCTII UTILITARE ==========

function addAttr(element, name, type) {
    var attr = element.Attributes.AddNew(name, type);
    attr.Update();
}

function addMethod(element, name, returnType) {
    var method = element.Methods.AddNew(name, returnType);
    method.Update();
}

function placeDiagramObject(diagram, element, x, y, w, h, seq) {
    var posStr = "l=" + x + ";r=" + (x + w) + ";t=" + y + ";b=" + (y + h) + ";";
    var dObj = diagram.DiagramObjects.AddNew(posStr, "");
    dObj.ElementID = element.ElementID;
    dObj.Sequence = seq;
    dObj.Update();
}

function addConnector(source, target, label, type, srcCard, tgtCard) {
    var conn = source.Connectors.AddNew(label, type);
    conn.SupplierID = target.ElementID;
    conn.ClientEnd.Cardinality = srcCard;
    conn.SupplierEnd.Cardinality = tgtCard;
    conn.Update();
    return conn;
}

function addComposition(whole, part, label, wholeCard, partCard) {
    var conn = whole.Connectors.AddNew(label, "Aggregation");
    conn.SupplierID = part.ElementID;
    conn.Subtype = "Strong";
    conn.ClientEnd.Cardinality = wholeCard;
    conn.SupplierEnd.Cardinality = partCard;
    conn.Update();
    return conn;
}

function addDependency(source, target, label) {
    var conn = source.Connectors.AddNew(label, "Dependency");
    conn.SupplierID = target.ElementID;
    conn.Update();
    return conn;
}

function addDiagramLink(diagram, connector) {
    var dl = diagram.DiagramLinks.AddNew("", "");
    dl.ConnectorID = connector.ConnectorID;
    dl.Update();
}

main();
