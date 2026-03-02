!INC Local Scripts.EAConstants-JScript

/*
 * ST-1 Diagrama de Stare – Sesiunea de autentificare
 * Aplicatia ATLAS – ciclul de viata al sesiunii utilizatorului
 *
 * Obiect modelat: Sesiunea de autentificare (AuthStatus)
 * Surse reale din cod:
 *   auth_state.dart → enum AuthStatus { unknown, loading, authenticated, unauthenticated, error }
 *   auth_bloc.dart → tranzitii intre stari
 *   auth.controller.ts → login(), register(), refreshToken(), logout()
 *
 * Layout ORIZONTAL cu stare compusa "Verificare credentiale"
 *   (sub-stari: Validare email, Validare parola — entry/ cu date concrete)
 *
 *  [Initial] → Sesiune necunoscuta → ┌─ Verificare credentiale ─┐ →[Date corecte]→ Sesiune activa → Sesiune inchisa → (Final)
 *                     ↑               │  Validare email           │                      ↓
 *               [Date incorecte]←─────│  entry / email            │               Reinnoire token
 *                                     │  Validare parola          │                ↓           ↑
 *                                     │  entry / parola hash      │          [refresh valid]   │
 *                                     └──────────────────────────┘                ↓
 *                                                                          (Token expirat)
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
    Session.Output("ST-1 DIAGRAMA DE STARE - Sesiune autentificare");
    Session.Output("========================================");

    // ========== PARAMETRI LAYOUT ORIZONTAL ==========
    var STATE_W = 190;
    var STATE_H = 70;
    var NODE_SIZE = 30;
    var ROW_Y = 150;
    var ROW_Y2 = 320;

    var COL_0 = 30;
    var COL_1 = 120;        // Sesiune necunoscuta
    var COL_2 = 380;        // Verificare credentiale (composite)
    var COL_3 = 740;        // Sesiune activa
    var COL_4 = 990;        // Sesiune inchisa
    var COL_5 = 1200;       // Final

    var COMP_W = 290;
    var COMP_H = 250;
    var SUB_W = 230;
    var SUB_H = 60;

    // ========== PUNCTUL INITIAL ==========
    var nodeStart = thePackage.Elements.AddNew("", "StateNode");
    nodeStart.Subtype = 100;
    nodeStart.Update();

    // ========== STARI PRINCIPALE ==========
    var stNecunoscuta = thePackage.Elements.AddNew("Sesiune necunoscuta", "State");
    stNecunoscuta.Update();

    // Stare compusa: Verificare credentiale
    var stVerificare = thePackage.Elements.AddNew("Verificare credentiale", "State");
    stVerificare.Update();

    // Sub-stari
    var stValidEmail = thePackage.Elements.AddNew("Validare email", "State");
    stValidEmail.Update();
    var behEmail = stValidEmail.Methods.AddNew("entry", "");
    behEmail.Notes = "email";
    behEmail.Update();
    stValidEmail.Methods.Refresh();
    stValidEmail.Update();

    var stValidParola = thePackage.Elements.AddNew("Validare parola", "State");
    stValidParola.Update();
    var behParola = stValidParola.Methods.AddNew("entry", "");
    behParola.Notes = "parola hash Argon2";
    behParola.Update();
    stValidParola.Methods.Refresh();
    stValidParola.Update();

    var stActiva = thePackage.Elements.AddNew("Sesiune activa", "State");
    stActiva.Update();

    var stReinnoire = thePackage.Elements.AddNew("Reinnoire token JWT", "State");
    stReinnoire.Update();

    var stInchisa = thePackage.Elements.AddNew("Sesiune inchisa", "State");
    stInchisa.Update();

    // ========== PUNCTE FINALE ==========
    var nodeEnd = thePackage.Elements.AddNew("Final", "StateNode");
    nodeEnd.Subtype = 101;
    nodeEnd.Update();

    var nodeEndExpirat = thePackage.Elements.AddNew("TokenExpirat", "StateNode");
    nodeEndExpirat.Subtype = 101;
    nodeEndExpirat.Update();

    thePackage.Elements.Refresh();
    Session.Output("✓ Create 6 stari (2 sub-stari) + 2 puncte finale");

    // ========== DIAGRAMA ==========
    var diagram = thePackage.Diagrams.AddNew("ST-1 Sesiune autentificare", "Statechart");
    diagram.Update();
    thePackage.Diagrams.Refresh();

    // ========== POZITIONARE ORIZONTALA ==========
    var seq = 1;

    // Initial
    placeDiagramObject(diagram, nodeStart, COL_0, ROW_Y + 20, NODE_SIZE, NODE_SIZE, seq++);

    // Sesiune necunoscuta
    placeDiagramObject(diagram, stNecunoscuta, COL_1, ROW_Y, STATE_W, STATE_H, seq++);

    // Verificare credentiale (composite)
    placeDiagramObject(diagram, stVerificare, COL_2, ROW_Y - 60, COMP_W, COMP_H, seq++);

    // Sub-stari in Verificare credentiale
    placeDiagramObject(diagram, stValidEmail, COL_2 + 30, ROW_Y - 20, SUB_W, SUB_H, seq++);
    placeDiagramObject(diagram, stValidParola, COL_2 + 30, ROW_Y + 70, SUB_W, SUB_H, seq++);

    // Sesiune activa
    placeDiagramObject(diagram, stActiva, COL_3, ROW_Y, STATE_W, STATE_H, seq++);

    // Sesiune inchisa
    placeDiagramObject(diagram, stInchisa, COL_4, ROW_Y, STATE_W, STATE_H, seq++);

    // Final
    placeDiagramObject(diagram, nodeEnd, COL_5, ROW_Y + 20, NODE_SIZE, NODE_SIZE, seq++);

    // Reinnoire token JWT (sub Sesiune activa)
    placeDiagramObject(diagram, stReinnoire, COL_3, ROW_Y2, STATE_W, STATE_H, seq++);

    // TokenExpirat (sub Reinnoire)
    placeDiagramObject(diagram, nodeEndExpirat,
        COL_3 + STATE_W/2 - NODE_SIZE/2, ROW_Y2 + 120, NODE_SIZE, NODE_SIZE, seq++);

    diagram.DiagramObjects.Refresh();

    // ========== TRANZITII ==========
    var rels = [];

    // Initial → Sesiune necunoscuta
    rels.push(addTransition(nodeStart, stNecunoscuta, "lansare aplicatie"));

    // Sesiune necunoscuta → Verificare credentiale
    rels.push(addTransition(stNecunoscuta, stVerificare, "introduce credentiale"));

    // Verificare credentiale → Sesiune necunoscuta [Date incorecte]
    rels.push(addTransitionGuard(stVerificare, stNecunoscuta,
        "[Date incorecte]", ""));

    // Verificare credentiale → Sesiune activa [Date corecte]
    rels.push(addTransitionGuard(stVerificare, stActiva,
        "[Date corecte]", ""));

    // Sesiune activa → Sesiune inchisa
    rels.push(addTransition(stActiva, stInchisa, "deconectare"));

    // Sesiune inchisa → Final
    rels.push(addTransition(stInchisa, nodeEnd, ""));

    // Sesiune activa → Reinnoire token JWT [token expirat]
    rels.push(addTransitionGuard(stActiva, stReinnoire,
        "[token expirat]", ""));

    // Reinnoire token JWT → Sesiune activa [refresh valid]
    rels.push(addTransitionGuard(stReinnoire, stActiva,
        "[refresh valid]", ""));

    // Reinnoire token JWT → TokenExpirat [refresh expirat]
    rels.push(addTransitionGuard(stReinnoire, nodeEndExpirat,
        "[refresh expirat]", ""));

    for (var i = 0; i < rels.length; i++) {
        addDiagramLink(diagram, rels[i]);
    }

    diagram.DiagramLinks.Refresh();
    Repository.ReloadDiagram(diagram.DiagramID);

    Session.Output("========================================");
    Session.Output("DIAGRAMA CREATA CU SUCCES!");
    Session.Output("Stari: 6 (2 sub-stari) | Puncte finale: 2 | Tranzitii: " + rels.length);
    Session.Output("========================================");
    Session.Prompt("ST-1 Sesiune autentificare creata!", promptOK);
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
