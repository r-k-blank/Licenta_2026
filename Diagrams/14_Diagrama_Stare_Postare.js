!INC Local Scripts.EAConstants-JScript

/*
 * ST-2 Diagrama de Stare – Postarea utilizatorului
 * Aplicatia ATLAS – ciclul de viata al unei postari (single sau journey)
 *
 * Obiect modelat: Postarea (Post)
 * Surse reale din cod:
 *   schema.prisma → Post(mainTitle, type, country, isPrivate, likesCount, commentsCount)
 *   schema.prisma → PostItem(imageUrl, locationName, description, lat, lng, orderIndex)
 *   create_post_screen.dart → selectare imagine, locatie, descriere
 *   create_journey_screen.dart → selectare calatorie, activitati, fotografii multiple
 *   post.service.ts → create(), likePost(), unlikePost(), remove()
 *   upload.service.ts → uploadFile() → MinIO atlas-photos bucket
 *
 * Layout ORIZONTAL cu stare compusa "Creare continut postare"
 *   (sub-stari: Selectare imagine, Adaugare locatie si descriere)
 *
 *  [Initial] → Selectare tip postare → ┌─ Creare continut postare ──┐ → Incarcare imagine MinIO → Postare publicata → Postare stearsa → (Final)
 *                                       │ Selectare imagine           │                                   ↓
 *                                       │ entry / camera, imageQ 70   │                           Postare apreciata
 *                                       │ Adaugare locatie descriere  │                                   ↓
 *                                       │ entry / GPS, geocodare      │                           Postare comentata
 *                                       └────────────────────────────┘
 *                                              ↑ [Date incomplete]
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
    Session.Output("ST-2 DIAGRAMA DE STARE - Postare");
    Session.Output("========================================");

    // ========== PARAMETRI LAYOUT ORIZONTAL ==========
    var STATE_W = 210;
    var STATE_H = 70;
    var NODE_SIZE = 30;
    var ROW_Y = 160;
    var ROW_Y2 = 350;

    var COL_0 = 30;
    var COL_1 = 120;        // Selectare tip postare
    var COL_2 = 400;        // Creare continut (composite)
    var COL_3 = 790;        // Incarcare imagine MinIO
    var COL_4 = 1060;       // Postare publicata
    var COL_5 = 1330;       // Postare stearsa
    var COL_6 = 1560;       // Final

    var COMP_W = 320;
    var COMP_H = 250;
    var SUB_W = 270;
    var SUB_H = 60;

    // ========== PUNCTUL INITIAL ==========
    var nodeStart = thePackage.Elements.AddNew("", "StateNode");
    nodeStart.Subtype = 100;
    nodeStart.Update();

    // ========== STARI PRINCIPALE ==========
    var stSelectare = thePackage.Elements.AddNew("Selectare tip postare", "State");
    stSelectare.Update();

    // Stare compusa: Creare continut postare
    var stCreare = thePackage.Elements.AddNew("Creare continut postare", "State");
    stCreare.Update();

    // Sub-stari
    var stImagine = thePackage.Elements.AddNew("Selectare imagine", "State");
    stImagine.Update();
    var behImg = stImagine.Methods.AddNew("entry", "");
    behImg.Notes = "camera, imageQuality 70";
    behImg.Update();
    stImagine.Methods.Refresh();
    stImagine.Update();

    var stLocatie = thePackage.Elements.AddNew("Adaugare locatie si descriere", "State");
    stLocatie.Update();
    var behLoc = stLocatie.Methods.AddNew("entry", "");
    behLoc.Notes = "GPS, geocodare Nominatim";
    behLoc.Update();
    stLocatie.Methods.Refresh();
    stLocatie.Update();

    var stIncarcare = thePackage.Elements.AddNew("Incarcare imagine MinIO", "State");
    stIncarcare.Update();

    var stPublicata = thePackage.Elements.AddNew("Postare publicata", "State");
    stPublicata.Update();

    var stApreciata = thePackage.Elements.AddNew("Postare apreciata", "State");
    stApreciata.Update();

    var stComentata = thePackage.Elements.AddNew("Postare comentata", "State");
    stComentata.Update();

    var stStearsa = thePackage.Elements.AddNew("Postare stearsa", "State");
    stStearsa.Update();

    // ========== PUNCTE FINALE ==========
    var nodeEnd = thePackage.Elements.AddNew("Final", "StateNode");
    nodeEnd.Subtype = 101;
    nodeEnd.Update();

    thePackage.Elements.Refresh();
    Session.Output("✓ Create 8 stari (2 sub-stari) + 1 punct final");

    // ========== DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("ST-2 Postare utilizator", "Statechart");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ========== POZITIONARE ORIZONTALA ==========
    var seq = 1;

    // Initial
    placeDiagramObject(diagram, nodeStart, COL_0, ROW_Y + 20, NODE_SIZE, NODE_SIZE, seq++);

    // Selectare tip postare
    placeDiagramObject(diagram, stSelectare, COL_1, ROW_Y, STATE_W, STATE_H, seq++);

    // Creare continut postare (composite)
    placeDiagramObject(diagram, stCreare, COL_2, ROW_Y - 60, COMP_W, COMP_H, seq++);

    // Sub-stari
    placeDiagramObject(diagram, stImagine, COL_2 + 25, ROW_Y - 20, SUB_W, SUB_H, seq++);
    placeDiagramObject(diagram, stLocatie, COL_2 + 25, ROW_Y + 70, SUB_W, SUB_H, seq++);

    // Incarcare imagine MinIO
    placeDiagramObject(diagram, stIncarcare, COL_3, ROW_Y, STATE_W, STATE_H, seq++);

    // Postare publicata
    placeDiagramObject(diagram, stPublicata, COL_4, ROW_Y, STATE_W, STATE_H, seq++);

    // Postare stearsa
    placeDiagramObject(diagram, stStearsa, COL_5, ROW_Y, STATE_W, STATE_H, seq++);

    // Final
    placeDiagramObject(diagram, nodeEnd, COL_6, ROW_Y + 20, NODE_SIZE, NODE_SIZE, seq++);

    // Postare apreciata (sub Publicata)
    placeDiagramObject(diagram, stApreciata, COL_4, ROW_Y2, STATE_W, STATE_H, seq++);

    // Postare comentata (sub Apreciata)
    placeDiagramObject(diagram, stComentata, COL_4, ROW_Y2 + 110, STATE_W, STATE_H, seq++);

    diagram.DiagramObjects.Refresh();

    // ========== TRANZITII ==========
    var rels = [];

    // Initial → Selectare tip postare
    rels.push(addTransition(nodeStart, stSelectare, "utilizator creeaza postare"));

    // Selectare tip postare → Creare continut postare
    rels.push(addTransitionGuard(stSelectare, stCreare,
        "[single sau journey]", ""));

    // Creare continut → Creare continut (self-loop) [Date incomplete]
    rels.push(addTransitionGuard(stCreare, stCreare,
        "[Date incomplete]", ""));

    // Creare continut → Incarcare imagine MinIO [Date complete]
    rels.push(addTransitionGuard(stCreare, stIncarcare,
        "[Date complete]", ""));

    // Incarcare imagine MinIO → Postare publicata
    rels.push(addTransition(stIncarcare, stPublicata, "POST /posts"));

    // Postare publicata → Postare apreciata
    rels.push(addTransition(stPublicata, stApreciata, "like de la utilizator"));

    // Postare apreciata → Postare publicata
    rels.push(addTransition(stApreciata, stPublicata, "unlike"));

    // Postare publicata → Postare comentata
    rels.push(addTransition(stPublicata, stComentata, "adaugare comentariu"));

    // Postare comentata → Postare publicata
    rels.push(addTransition(stComentata, stPublicata, "stergere comentariu"));

    // Postare publicata → Postare stearsa
    rels.push(addTransition(stPublicata, stStearsa, "DELETE /posts/:id"));

    // Postare stearsa → Final
    rels.push(addTransition(stStearsa, nodeEnd, ""));

    for (var i = 0; i < rels.length; i++) {
        addDiagramLink(diagram, rels[i]);
    }

    diagram.DiagramLinks.Refresh();
    Repository.ReloadDiagram(diagram.DiagramID);

    Session.Output("========================================");
    Session.Output("DIAGRAMA CREATA CU SUCCES!");
    Session.Output("Stari: 8 (2 sub-stari) | Punct final: 1 | Tranzitii: " + rels.length);
    Session.Output("========================================");
    Session.Prompt("ST-2 Postare utilizator creata!", promptOK);
}

// ========== FUNCTII UTILITARE ==========

function addTransition(source, target, label) {
    var conn = source.Connectors.AddNew(label, "StateFlow");
    conn.SupplierID = target.ElementID;
    conn.Update();
    return conn;
}

function addTransitionGuard(source, target, guard, comment) {
    var conn = source.Connectors.AddNew(comment, "StateFlow");
    conn.SupplierID = target.ElementID;
    conn.TransitionGuard = guard;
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
