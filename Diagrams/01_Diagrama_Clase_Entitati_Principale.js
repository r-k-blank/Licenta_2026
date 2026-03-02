!INC Local Scripts.EAConstants-JScript

/*
 * CLS-1 Diagrama de Clase – Model social (entitati DB)
 * Aplicatia ATLAS – structura statica a modulului social:
 * Utilizator, Postare, ElementPostare, Apreciere, Comentariu,
 * ApreciereComentariu, Urmarire
 *
 * Relatii:
 *   Utilizator —[creeaza]—> Postare              (Asociere, 1 la 0..*)
 *   Utilizator —[urmareste]—> Urmarire            (Asociere, 1 la 0..*)
 *   Postare ◆—[contine]—> ElementPostare          (Compozitie, 1 la 1..*)
 *   Postare ◆—[primeste]—> Apreciere              (Compozitie, 1 la 0..*)
 *   Postare ◆—[are]—> Comentariu                  (Compozitie, 1 la 0..*)
 *   Comentariu —[raspunde la]—> Comentariu         (Asociere, 0..1 la 0..*)
 *   Comentariu ◆—[primeste]—> ApreciereComentariu  (Compozitie, 1 la 0..*)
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
    Session.Output("CLS-1 Model social (entitati DB)");
    Session.Output("========================================");

    // ========== PARAMETRI DE LAYOUT ==========
    var START_X = 50;
    var START_Y = 50;
    var CLASS_W = 230;
    var CLASS_H = 200;
    var SPACING_X = 290;
    var SPACING_Y = 280;

    // ========== CREAZA CLASELE ==========
    // Regula prof. Sava N.: denumirea clasei = substantiv

    // 1. Utilizator – clasa centrala, persoana care foloseste sistemul
    var clsUser = thePackage.Elements.AddNew("Utilizator", "Class");
    clsUser.Update();
    addAttr(clsUser, "email", "String");
    addAttr(clsUser, "numeUtilizator", "String");
    addAttr(clsUser, "avatar", "String");
    addAttr(clsUser, "bio", "String");
    addAttr(clsUser, "estePrivat", "Boolean");
    addMethod(clsUser, "autentificare", "Boolean");
    addMethod(clsUser, "actualizeazaProfil", "void");
    clsUser.Update();

    // 2. Postare – continut publicat de utilizator (tip: simpla sau calatorie)
    var clsPost = thePackage.Elements.AddNew("Postare", "Class");
    clsPost.Update();
    addAttr(clsPost, "titluPrincipal", "String");
    addAttr(clsPost, "tip", "String");
    addAttr(clsPost, "tara", "String");
    addAttr(clsPost, "estePrivata", "Boolean");
    addAttr(clsPost, "nrAprecieri", "Int");
    addAttr(clsPost, "nrComentarii", "Int");
    addMethod(clsPost, "adaugaElement", "void");
    clsPost.Update();

    // 3. ElementPostare – parte componenta a unei postari (imagine + locatie)
    var clsPostItem = thePackage.Elements.AddNew("ElementPostare", "Class");
    clsPostItem.Update();
    addAttr(clsPostItem, "urlImagine", "String");
    addAttr(clsPostItem, "numeLocatie", "String");
    addAttr(clsPostItem, "descriere", "String");
    addAttr(clsPostItem, "latitudine", "Float");
    addAttr(clsPostItem, "longitudine", "Float");
    addAttr(clsPostItem, "indexOrdine", "Int");
    clsPostItem.Update();

    // 4. Apreciere – un like pe o postare
    var clsLike = thePackage.Elements.AddNew("Apreciere", "Class");
    clsLike.Update();
    addAttr(clsLike, "utilizatorId", "String");
    addAttr(clsLike, "postareId", "String");
    addAttr(clsLike, "creatLa", "DateTime");
    clsLike.Update();

    // 5. Comentariu – text asociat unei postari, poate fi raspuns la alt comentariu
    var clsComment = thePackage.Elements.AddNew("Comentariu", "Class");
    clsComment.Update();
    addAttr(clsComment, "continut", "String");
    addAttr(clsComment, "nrAprecieri", "Int");
    addAttr(clsComment, "parinteId", "String");
    addMethod(clsComment, "adaugaRaspuns", "void");
    clsComment.Update();

    // 6. ApreciereComentariu – un like pe un comentariu
    var clsCommentLike = thePackage.Elements.AddNew("ApreciereComentariu", "Class");
    clsCommentLike.Update();
    addAttr(clsCommentLike, "utilizatorId", "String");
    addAttr(clsCommentLike, "comentariuId", "String");
    addAttr(clsCommentLike, "creatLa", "DateTime");
    clsCommentLike.Update();

    // 7. Urmarire – relatie follow intre doi utilizatori
    var clsFollow = thePackage.Elements.AddNew("Urmarire", "Class");
    clsFollow.Update();
    addAttr(clsFollow, "urmaritorId", "String");
    addAttr(clsFollow, "urmaritId", "String");
    addAttr(clsFollow, "status", "String");
    addAttr(clsFollow, "creatLa", "DateTime");
    clsFollow.Update();

    thePackage.Elements.Refresh();
    Session.Output("✓ Create 7 clase");

    // ========== CREAZA DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("CLS-1 Model social (entitati DB)", "Logical");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ========== POZITIONARE PE DIAGRAMA ==========
    // Randul 1: Utilizator (stanga), Postare (centru), ElementPostare (dreapta)
    placeDiagramObject(diagram, clsUser, START_X, START_Y, CLASS_W, CLASS_H, 1);
    placeDiagramObject(diagram, clsPost, START_X + SPACING_X, START_Y, CLASS_W, CLASS_H, 2);
    placeDiagramObject(diagram, clsPostItem, START_X + SPACING_X * 2, START_Y, CLASS_W, 180, 3);

    // Randul 2: Apreciere (stanga), Comentariu (centru), ApreciereComentariu (dreapta)
    placeDiagramObject(diagram, clsLike, START_X, START_Y + SPACING_Y, CLASS_W, 140, 4);
    placeDiagramObject(diagram, clsComment, START_X + SPACING_X, START_Y + SPACING_Y, CLASS_W, 170, 5);
    placeDiagramObject(diagram, clsCommentLike, START_X + SPACING_X * 2, START_Y + SPACING_Y, CLASS_W, 140, 6);

    // Randul 3: Urmarire (centru, sub Comentariu)
    placeDiagramObject(diagram, clsFollow, START_X, START_Y + SPACING_Y * 2, CLASS_W, 160, 7);

    diagram.DiagramObjects.Refresh();

    // ========== RELATII ==========
    // Reguli prof. Sava N.:
    //   Compozitie = partea NU POATE exista fara intreg (cascade delete in Prisma)
    //   Asociere = legatura generica intre clase
    //   Multiplicitate 1:1 NU se scrie (implicit)

    // 1. Utilizator → Postare: Asociere "creeaza" (1 la 0..*)
    //    Un utilizator creeaza zero sau mai multe postari
    var rel1 = addConnector(clsUser, clsPost, "creeaza", "Association", "", "0..*");
    addDiagramLink(diagram, rel1);

    // 2. Postare ◆→ ElementPostare: Compozitie "contine" (1 la 1..*)
    //    Postarea contine cel putin un element; fara postare elementul NU exista
    var rel2 = addComposition(clsPost, clsPostItem, "contine", "", "1..*");
    addDiagramLink(diagram, rel2);

    // 3. Postare ◆→ Apreciere: Compozitie "primeste" (1 la 0..*)
    //    Aprecierile dispar cand postarea e stearsa (Cascade in Prisma)
    var rel3 = addComposition(clsPost, clsLike, "primeste", "", "0..*");
    addDiagramLink(diagram, rel3);

    // 4. Postare ◆→ Comentariu: Compozitie "are" (1 la 0..*)
    //    Comentariile dispar cand postarea e stearsa (Cascade in Prisma)
    var rel4 = addComposition(clsPost, clsComment, "are", "", "0..*");
    addDiagramLink(diagram, rel4);

    // 5. Comentariu → Comentariu: Asociere "raspunde la" (0..1 la 0..*)
    //    Un comentariu poate fi raspuns la alt comentariu (self-referencing)
    var rel5 = addConnector(clsComment, clsComment, "raspunde la", "Association", "0..1", "0..*");
    addDiagramLink(diagram, rel5);

    // 6. Comentariu ◆→ ApreciereComentariu: Compozitie "primeste" (1 la 0..*)
    //    Aprecierile pe comentariu dispar la stergerea comentariului
    var rel6 = addComposition(clsComment, clsCommentLike, "primeste", "", "0..*");
    addDiagramLink(diagram, rel6);

    // 7. Utilizator → Urmarire: Asociere "urmareste" (1 la 0..*)
    //    Un utilizator poate urmari zero sau mai multi utilizatori
    var rel7 = addConnector(clsUser, clsFollow, "urmareste", "Association", "", "0..*");
    addDiagramLink(diagram, rel7);

    diagram.DiagramLinks.Refresh();

    // ========== FINALIZARE ==========
    Repository.ReloadDiagram(diagram.DiagramID);

    Session.Output("========================================");
    Session.Output("DIAGRAMA CREATA CU SUCCES!");
    Session.Output("========================================");
    Session.Output("Clase: 7 | Relatii: 7");
    Session.Output("  Compozitii: 4 (ElementPostare, Apreciere, Comentariu, ApreciereComentariu)");
    Session.Output("  Asocieri: 3 (creeaza, raspunde la, urmareste)");
    Session.Prompt("CLS-1 Model social creata!", promptOK);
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

function addDiagramLink(diagram, connector) {
    var dl = diagram.DiagramLinks.AddNew("", "");
    dl.ConnectorID = connector.ConnectorID;
    dl.Update();
}

main();
