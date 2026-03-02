!INC Local Scripts.EAConstants-JScript

/*
 * CLS-2 Diagrama de Clase – Model calatorii si AI
 * Aplicatia ATLAS – structura statica a modulului de calatorii:
 * Utilizator, Calatorie, Activitate, ElementDorinta, ConversatieAI, MesajAI
 *
 * Relatii:
 *   Utilizator —[planifica]—> Calatorie            (Asociere, 1 la 0..*)
 *   Utilizator —[salveaza]—> ElementDorinta         (Asociere, 1 la 0..*)
 *   Utilizator —[initiaza]—> ConversatieAI          (Asociere, 1 la 0..*)
 *   Calatorie ◆—[include]—> Activitate             (Compozitie, 1 la 0..*)
 *   ConversatieAI ◆—[contine]—> MesajAI            (Compozitie, 1 la 0..*)
 *   ConversatieAI —[genereaza]—> Calatorie          (Asociere, 0..1 la 0..1)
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
    Session.Output("CLS-2 Model calatorii si AI");
    Session.Output("========================================");

    // ========== PARAMETRI DE LAYOUT ==========
    var START_X = 50;
    var START_Y = 50;
    var CLASS_W = 250;
    var CLASS_H = 200;
    var SPACING_X = 310;
    var SPACING_Y = 280;

    // ========== CREAZA CLASELE ==========

    // 1. Utilizator – persoana care planifica calatorii si foloseste AI
    var clsUser = thePackage.Elements.AddNew("Utilizator", "Class");
    clsUser.Update();
    addAttr(clsUser, "email", "String");
    addAttr(clsUser, "numeUtilizator", "String");
    addAttr(clsUser, "avatar", "String");
    addMethod(clsUser, "planificaCalatorie", "Calatorie");
    addMethod(clsUser, "initiazaConversatieAI", "ConversatieAI");
    clsUser.Update();

    // 2. Calatorie – un plan de calatorie creat de utilizator sau generat de AI
    var clsTrip = thePackage.Elements.AddNew("Calatorie", "Class");
    clsTrip.Update();
    addAttr(clsTrip, "titlu", "String");
    addAttr(clsTrip, "urlImagine", "String");
    addAttr(clsTrip, "dataInceput", "DateTime");
    addAttr(clsTrip, "buget", "Float");
    addMethod(clsTrip, "adaugaActivitate", "void");
    addMethod(clsTrip, "calculeazaTraseu", "void");
    clsTrip.Update();

    // 3. Activitate – un punct din itinerarul calatoriei
    var clsActivity = thePackage.Elements.AddNew("Activitate", "Class");
    clsActivity.Update();
    addAttr(clsActivity, "titlu", "String");
    addAttr(clsActivity, "descriere", "String");
    addAttr(clsActivity, "ora", "DateTime");
    addAttr(clsActivity, "tip", "String");
    addAttr(clsActivity, "latitudine", "Float");
    addAttr(clsActivity, "longitudine", "Float");
    clsActivity.Update();

    // 4. ElementDorinta – loc salvat in lista de dorinte (wishlist)
    var clsWish = thePackage.Elements.AddNew("ElementDorinta", "Class");
    clsWish.Update();
    addAttr(clsWish, "titlu", "String");
    addAttr(clsWish, "descriere", "String");
    addAttr(clsWish, "tip", "String");
    addAttr(clsWish, "latitudine", "Float");
    addAttr(clsWish, "longitudine", "Float");
    clsWish.Update();

    // 5. ConversatieAI – sesiune de dialog cu asistentul AI
    var clsAIConv = thePackage.Elements.AddNew("ConversatieAI", "Class");
    clsAIConv.Update();
    addAttr(clsAIConv, "titlu", "String");
    addAttr(clsAIConv, "calatorieGenerataId", "String");
    addMethod(clsAIConv, "trimiteMesaj", "MesajAI");
    addMethod(clsAIConv, "genereazaCalatorie", "Calatorie");
    clsAIConv.Update();

    // 6. MesajAI – un mesaj individual in conversatia cu AI
    var clsAIMsg = thePackage.Elements.AddNew("MesajAI", "Class");
    clsAIMsg.Update();
    addAttr(clsAIMsg, "rol", "String");
    addAttr(clsAIMsg, "continut", "String");
    addAttr(clsAIMsg, "creatLa", "DateTime");
    clsAIMsg.Update();

    thePackage.Elements.Refresh();
    Session.Output("✓ Create 6 clase");

    // ========== CREAZA DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("CLS-2 Model calatorii si AI", "Logical");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ========== POZITIONARE PE DIAGRAMA ==========
    // Randul 1: Utilizator (stanga), Calatorie (centru), Activitate (dreapta)
    placeDiagramObject(diagram, clsUser, START_X, START_Y, CLASS_W, CLASS_H, 1);
    placeDiagramObject(diagram, clsTrip, START_X + SPACING_X, START_Y, CLASS_W, CLASS_H, 2);
    placeDiagramObject(diagram, clsActivity, START_X + SPACING_X * 2, START_Y, CLASS_W, 180, 3);

    // Randul 2: ElementDorinta (stanga), ConversatieAI (centru), MesajAI (dreapta)
    placeDiagramObject(diagram, clsWish, START_X, START_Y + SPACING_Y, CLASS_W, 180, 4);
    placeDiagramObject(diagram, clsAIConv, START_X + SPACING_X, START_Y + SPACING_Y, CLASS_W, CLASS_H, 5);
    placeDiagramObject(diagram, clsAIMsg, START_X + SPACING_X * 2, START_Y + SPACING_Y, CLASS_W, 150, 6);

    diagram.DiagramObjects.Refresh();

    // ========== RELATII ==========

    // 1. Utilizator → Calatorie: Asociere "planifica" (1 la 0..*)
    //    Un utilizator poate planifica zero sau mai multe calatorii
    var rel1 = addConnector(clsUser, clsTrip, "planifica", "Association", "", "0..*");
    addDiagramLink(diagram, rel1);

    // 2. Calatorie ◆→ Activitate: Compozitie "include" (1 la 0..*)
    //    Activitatile NU pot exista fara calatorie (Cascade delete in Prisma)
    var rel2 = addComposition(clsTrip, clsActivity, "include", "", "0..*");
    addDiagramLink(diagram, rel2);

    // 3. Utilizator → ElementDorinta: Asociere "salveaza" (1 la 0..*)
    //    Un utilizator poate salva locuri in lista de dorinte
    var rel3 = addConnector(clsUser, clsWish, "salveaza", "Association", "", "0..*");
    addDiagramLink(diagram, rel3);

    // 4. Utilizator → ConversatieAI: Asociere "initiaza" (1 la 0..*)
    //    Un utilizator poate initia mai multe conversatii cu AI
    var rel4 = addConnector(clsUser, clsAIConv, "initiaza", "Association", "", "0..*");
    addDiagramLink(diagram, rel4);

    // 5. ConversatieAI ◆→ MesajAI: Compozitie "contine" (1 la 0..*)
    //    Mesajele AI NU pot exista fara conversatie (Cascade delete)
    var rel5 = addComposition(clsAIConv, clsAIMsg, "contine", "", "0..*");
    addDiagramLink(diagram, rel5);

    // 6. ConversatieAI → Calatorie: Asociere "genereaza" (0..1 la 0..1)
    //    O conversatie AI poate genera cel mult o calatorie (optionala)
    var rel6 = addConnector(clsAIConv, clsTrip, "genereaza", "Association", "0..1", "0..1");
    addDiagramLink(diagram, rel6);

    diagram.DiagramLinks.Refresh();

    // ========== FINALIZARE ==========
    Repository.ReloadDiagram(diagram.DiagramID);

    Session.Output("========================================");
    Session.Output("DIAGRAMA CREATA CU SUCCES!");
    Session.Output("========================================");
    Session.Output("Clase: 6 | Relatii: 6");
    Session.Output("  Compozitii: 2 (Activitate, MesajAI)");
    Session.Output("  Asocieri: 4 (planifica, salveaza, initiaza, genereaza)");
    Session.Prompt("CLS-2 Model calatorii si AI creata!", promptOK);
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
