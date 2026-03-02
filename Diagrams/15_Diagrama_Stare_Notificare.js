!INC Local Scripts.EAConstants-JScript

/*
 * ST-3 Diagrama de Stare – Cererea de urmarire (Follow Request)
 * Aplicatia ATLAS – ciclul de viata al unei cereri de follow
 *
 * Obiect modelat: Cererea de urmarire (Follow)
 * Surse reale din cod:
 *   schema.prisma → Follow.status: "pending" | "active"
 *   schema.prisma → User.isPrivate: true/false
 *   schema.prisma → Notification.status: "accepted" | "declined"
 *   follow.service.ts → followUser(), acceptFollowRequest(), declineFollowRequest()
 *   notification.service.ts → NotificationType.FOLLOW_REQUEST, FOLLOW_ACCEPTED
 *
 * Layout ORIZONTAL cu stare compusa "Procesare cerere urmarire"
 *   (sub-stari: Verificare tip cont, Trimitere notificare cerere)
 *
 *  [Initial] → Cerere initiata → ┌── Procesare cerere urmarire ──┐ →[cont public]→ Urmarire activa → (Final)
 *                                 │  Verificare tip cont           │
 *                                 │  entry / isPrivate             │
 *                                 │  Trimitere notificare cerere   │
 *                                 │  entry / follow_request, ntfy  │
 *                                 └───────────────────────────────┘
 *                                        ↓ [cont privat]
 *                                 Cerere in asteptare → [acceptata] → Urmarire activa
 *                                        ↓ [refuzata]
 *                                  (CerereRefuzata)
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
    Session.Output("ST-3 DIAGRAMA DE STARE - Cerere urmarire");
    Session.Output("========================================");

    // ========== PARAMETRI LAYOUT ORIZONTAL ==========
    var STATE_W = 200;
    var STATE_H = 70;
    var NODE_SIZE = 30;
    var ROW_Y = 150;
    var ROW_Y2 = 340;

    var COL_0 = 30;
    var COL_1 = 120;        // Cerere initiata
    var COL_2 = 390;        // Procesare cerere (composite)
    var COL_3 = 790;        // Urmarire activa
    var COL_4 = 1050;       // Final

    var COMP_W = 320;
    var COMP_H = 250;
    var SUB_W = 260;
    var SUB_H = 60;

    // ========== PUNCTUL INITIAL ==========
    var nodeStart = thePackage.Elements.AddNew("", "StateNode");
    nodeStart.Subtype = 100;
    nodeStart.Update();

    // ========== STARI PRINCIPALE ==========
    var stInitiata = thePackage.Elements.AddNew("Cerere initiata", "State");
    stInitiata.Update();

    // Stare compusa: Procesare cerere urmarire
    var stProcesare = thePackage.Elements.AddNew("Procesare cerere urmarire", "State");
    stProcesare.Update();

    // Sub-stari
    var stVerificare = thePackage.Elements.AddNew("Verificare tip cont", "State");
    stVerificare.Update();
    var behVerif = stVerificare.Methods.AddNew("entry", "");
    behVerif.Notes = "isPrivate";
    behVerif.Update();
    stVerificare.Methods.Refresh();
    stVerificare.Update();

    var stNotificare = thePackage.Elements.AddNew("Trimitere notificare cerere", "State");
    stNotificare.Update();
    var behNotif = stNotificare.Methods.AddNew("entry", "");
    behNotif.Notes = "follow_request, ntfy";
    behNotif.Update();
    stNotificare.Methods.Refresh();
    stNotificare.Update();

    var stAsteptare = thePackage.Elements.AddNew("Cerere in asteptare", "State");
    stAsteptare.Update();

    var stActiva = thePackage.Elements.AddNew("Urmarire activa", "State");
    stActiva.Update();

    // ========== PUNCTE FINALE ==========
    var nodeEnd = thePackage.Elements.AddNew("Final", "StateNode");
    nodeEnd.Subtype = 101;
    nodeEnd.Update();

    var nodeEndRefuzata = thePackage.Elements.AddNew("CerereRefuzata", "StateNode");
    nodeEndRefuzata.Subtype = 101;
    nodeEndRefuzata.Update();

    thePackage.Elements.Refresh();
    Session.Output("✓ Create 5 stari (2 sub-stari) + 2 puncte finale");

    // ========== DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("ST-3 Cerere urmarire", "Statechart");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ========== POZITIONARE ORIZONTALA ==========
    var seq = 1;

    // Initial
    placeDiagramObject(diagram, nodeStart, COL_0, ROW_Y + 20, NODE_SIZE, NODE_SIZE, seq++);

    // Cerere initiata
    placeDiagramObject(diagram, stInitiata, COL_1, ROW_Y, STATE_W, STATE_H, seq++);

    // Procesare cerere urmarire (composite)
    placeDiagramObject(diagram, stProcesare, COL_2, ROW_Y - 60, COMP_W, COMP_H, seq++);

    // Sub-stari
    placeDiagramObject(diagram, stVerificare, COL_2 + 30, ROW_Y - 20, SUB_W, SUB_H, seq++);
    placeDiagramObject(diagram, stNotificare, COL_2 + 30, ROW_Y + 70, SUB_W, SUB_H, seq++);

    // Urmarire activa (randul principal)
    placeDiagramObject(diagram, stActiva, COL_3, ROW_Y, STATE_W, STATE_H, seq++);

    // Final
    placeDiagramObject(diagram, nodeEnd, COL_4, ROW_Y + 20, NODE_SIZE, NODE_SIZE, seq++);

    // Cerere in asteptare (randul 2, sub composite)
    placeDiagramObject(diagram, stAsteptare, COL_2 + 30, ROW_Y2, STATE_W, STATE_H, seq++);

    // CerereRefuzata (sub Asteptare)
    placeDiagramObject(diagram, nodeEndRefuzata,
        COL_2 + 30 + STATE_W/2 - NODE_SIZE/2, ROW_Y2 + 130, NODE_SIZE, NODE_SIZE, seq++);

    diagram.DiagramObjects.Refresh();

    // ========== TRANZITII ==========
    var rels = [];

    // Initial → Cerere initiata
    rels.push(addTransition(nodeStart, stInitiata, "utilizator apasa Follow"));

    // Cerere initiata → Procesare cerere urmarire
    rels.push(addTransition(stInitiata, stProcesare, ""));

    // Procesare → Urmarire activa [cont public]
    rels.push(addTransitionGuard(stProcesare, stActiva,
        "[cont public]", ""));

    // Procesare → Cerere in asteptare [cont privat]
    rels.push(addTransitionGuard(stProcesare, stAsteptare,
        "[cont privat]", ""));

    // Cerere in asteptare → Urmarire activa [cerere acceptata]
    rels.push(addTransitionGuard(stAsteptare, stActiva,
        "[cerere acceptata]", ""));

    // Cerere in asteptare → CerereRefuzata [cerere refuzata]
    rels.push(addTransitionGuard(stAsteptare, nodeEndRefuzata,
        "[cerere refuzata]", ""));

    // Urmarire activa → Final
    rels.push(addTransition(stActiva, nodeEnd, "unfollow"));

    for (var i = 0; i < rels.length; i++) {
        addDiagramLink(diagram, rels[i]);
    }

    diagram.DiagramLinks.Refresh();
    Repository.ReloadDiagram(diagram.DiagramID);

    Session.Output("========================================");
    Session.Output("DIAGRAMA CREATA CU SUCCES!");
    Session.Output("Stari: 5 (2 sub-stari) | Puncte finale: 2 | Tranzitii: " + rels.length);
    Session.Output("========================================");
    Session.Prompt("ST-3 Cerere urmarire creata!", promptOK);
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
