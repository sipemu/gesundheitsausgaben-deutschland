/* @ts-self-types="./anofox_visualization.d.ts" */

/**
 * Ask in the builder (#195 M2-5): one conversation about the dashboard on
 * the page ([`crate::host::ask::session::Session`] — the server's own tool
 * checks, masking, caps and citation check). `web/assist.js` runs the loop
 * and the model calls; the page runs each panel read. Every method returns
 * JSON (`{ok}` / `{error}` where it can fail); a panic gives `{error}`.
 */
export class AskSession {
    __destroy_into_raw() {
        const ptr = this.__wbg_ptr;
        this.__wbg_ptr = 0;
        AskSessionFinalization.unregister(this);
        return ptr;
    }
    free() {
        const ptr = this.__destroy_into_raw();
        wasm.__wbg_asksession_free(ptr, 0);
    }
    /**
     * @param {string} input_json
     * @returns {string}
     */
    answer(input_json) {
        let deferred2_0;
        let deferred2_1;
        try {
            const ptr0 = passStringToWasm0(input_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
            const len0 = WASM_VECTOR_LEN;
            const ret = wasm.asksession_answer(this.__wbg_ptr, ptr0, len0);
            deferred2_0 = ret[0];
            deferred2_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
        }
    }
    /**
     * @param {string} view_json
     * @param {string} question
     * @returns {string}
     */
    begin(view_json, question) {
        let deferred3_0;
        let deferred3_1;
        try {
            const ptr0 = passStringToWasm0(view_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
            const len0 = WASM_VECTOR_LEN;
            const ptr1 = passStringToWasm0(question, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
            const len1 = WASM_VECTOR_LEN;
            const ret = wasm.asksession_begin(this.__wbg_ptr, ptr0, len0, ptr1, len1);
            deferred3_0 = ret[0];
            deferred3_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred3_0, deferred3_1, 1);
        }
    }
    /**
     * @param {string} hidden_json
     * @returns {string}
     */
    catalog(hidden_json) {
        let deferred2_0;
        let deferred2_1;
        try {
            const ptr0 = passStringToWasm0(hidden_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
            const len0 = WASM_VECTOR_LEN;
            const ret = wasm.asksession_catalog(this.__wbg_ptr, ptr0, len0);
            deferred2_0 = ret[0];
            deferred2_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
        }
    }
    /**
     * @returns {string}
     */
    limits() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.asksession_limits(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * @param {string} input_json
     * @returns {string}
     */
    list_panels(input_json) {
        let deferred2_0;
        let deferred2_1;
        try {
            const ptr0 = passStringToWasm0(input_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
            const len0 = WASM_VECTOR_LEN;
            const ret = wasm.asksession_list_panels(this.__wbg_ptr, ptr0, len0);
            deferred2_0 = ret[0];
            deferred2_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
        }
    }
    /**
     * @param {string} script
     */
    constructor(script) {
        const ptr0 = passStringToWasm0(script, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ret = wasm.asksession_new(ptr0, len0);
        this.__wbg_ptr = ret;
        AskSessionFinalization.register(this, this.__wbg_ptr, this);
        return this;
    }
    /**
     * @param {string} input_json
     * @returns {string}
     */
    option_panels(input_json) {
        let deferred2_0;
        let deferred2_1;
        try {
            const ptr0 = passStringToWasm0(input_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
            const len0 = WASM_VECTOR_LEN;
            const ret = wasm.asksession_option_panels(this.__wbg_ptr, ptr0, len0);
            deferred2_0 = ret[0];
            deferred2_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
        }
    }
    /**
     * @param {number} id
     * @param {string} error
     * @returns {string}
     */
    panel_error(id, error) {
        let deferred2_0;
        let deferred2_1;
        try {
            const ptr0 = passStringToWasm0(error, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
            const len0 = WASM_VECTOR_LEN;
            const ret = wasm.asksession_panel_error(this.__wbg_ptr, id, ptr0, len0);
            deferred2_0 = ret[0];
            deferred2_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
        }
    }
    /**
     * @param {string} input_json
     * @param {string} options_json
     * @returns {string}
     */
    panel_request(input_json, options_json) {
        let deferred3_0;
        let deferred3_1;
        try {
            const ptr0 = passStringToWasm0(input_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
            const len0 = WASM_VECTOR_LEN;
            const ptr1 = passStringToWasm0(options_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
            const len1 = WASM_VECTOR_LEN;
            const ret = wasm.asksession_panel_request(this.__wbg_ptr, ptr0, len0, ptr1, len1);
            deferred3_0 = ret[0];
            deferred3_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred3_0, deferred3_1, 1);
        }
    }
    /**
     * @param {number} id
     * @param {string} rows_json
     * @returns {string}
     */
    panel_result(id, rows_json) {
        let deferred2_0;
        let deferred2_1;
        try {
            const ptr0 = passStringToWasm0(rows_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
            const len0 = WASM_VECTOR_LEN;
            const ret = wasm.asksession_panel_result(this.__wbg_ptr, id, ptr0, len0);
            deferred2_0 = ret[0];
            deferred2_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
        }
    }
    /**
     * @returns {string}
     */
    system() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.asksession_system(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * @returns {string}
     */
    tools() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.asksession_tools(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
}
if (Symbol.dispose) AskSession.prototype[Symbol.dispose] = AskSession.prototype.free;

/**
 * A dashboard's header comments as `{"title","nav","group","tags","refresh",
 * "description","owner","certified","astables","markdown_style","layout","terms","tours",
 * "tour_autostart"}`, read by the parser the servers use
 * ([`crate::host::serving::parse_dashboard_meta`]), so the builder's sidebar
 * and a served folder place a dashboard alike. `title` is "" without
 * `-- @title`, `nav` and `group` are null without `-- @nav` / `-- @group`
 * (a reader shows `nav || title` as the compact nav/card label). `astables`
 * is `-- @astables on` (#401): true only when the author turned the
 * "▦ Charts as tables" bar on for this dashboard. `markdown_style` is
 * `-- @markdown_style` (#536, one of `"plain"`/`"card"`/`"callout"`), or
 * null without the header or with an unrecognized value. `tours` is
 * `[{"id","title","steps":[{"target","text"}]}]` (#518 PR B, empty without
 * any `-- @tour`); `tour_autostart` is the `-- @tour_autostart` id, or null.
 * @param {string} script
 * @returns {string}
 */
export function dashboard_meta(script) {
    let deferred2_0;
    let deferred2_1;
    try {
        const ptr0 = passStringToWasm0(script, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ret = wasm.dashboard_meta(ptr0, len0);
        deferred2_0 = ret[0];
        deferred2_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
    }
}

/**
 * A `::DIAGRAM_CHECK` statement's rows as the edited graph's problems
 * (#699): `[{node, from, to, status, message}]` — `node` for a node,
 * `from`/`to` for an edge, all three null for the whole graph.
 * @param {string} rows_json
 * @param {string} target_col
 * @returns {string}
 */
export function diagram_checks(rows_json, target_col) {
    let deferred3_0;
    let deferred3_1;
    try {
        const ptr0 = passStringToWasm0(rows_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(target_col, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ret = wasm.diagram_checks(ptr0, len0, ptr1, len1);
        deferred3_0 = ret[0];
        deferred3_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred3_0, deferred3_1, 1);
    }
}

/**
 * `::DIAGRAM` edit mode (#682, [`crate::diagram_edit`]): the graph a
 * diagram's rows draw, `{"nodes": [{id, type, label}], "edges": [{from,
 * to}]}` (`rows_json` / `roles_json` as [`render_panel`]).
 * @param {string} rows_json
 * @param {string} roles_json
 * @returns {string}
 */
export function diagram_graph(rows_json, roles_json) {
    let deferred3_0;
    let deferred3_1;
    try {
        const ptr0 = passStringToWasm0(rows_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(roles_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ret = wasm.diagram_graph(ptr0, len0, ptr1, len1);
        deferred3_0 = ret[0];
        deferred3_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred3_0, deferred3_1, 1);
    }
}

/**
 * A `::DIAGRAM_PALETTE` statement's rows as the node types an editable
 * diagram may add (#682): `[{type, label, connects_to: […]}]`.
 * @param {string} rows_json
 * @param {string} kind_col
 * @returns {string}
 */
export function diagram_palette(rows_json, kind_col) {
    let deferred3_0;
    let deferred3_1;
    try {
        const ptr0 = passStringToWasm0(rows_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(kind_col, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ret = wasm.diagram_palette(ptr0, len0, ptr1, len1);
        deferred3_0 = ret[0];
        deferred3_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred3_0, deferred3_1, 1);
    }
}

/**
 * #1235: a likely value and a 90 % range turned into the family's
 * parameters — see [`crate::distfield::from_range_json`].
 * @param {string} family
 * @param {number} likely
 * @param {number} lo
 * @param {number} hi
 * @returns {string}
 */
export function dist_from_range(family, likely, lo, hi) {
    let deferred2_0;
    let deferred2_1;
    try {
        const ptr0 = passStringToWasm0(family, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ret = wasm.dist_from_range(ptr0, len0, likely, lo, hi);
        deferred2_0 = ret[0];
        deferred2_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
    }
}

/**
 * #1235: a distribution field's value (its JSON object, or a text such as
 * `'Beta(2, 3)'`) checked and summarised — see [`crate::distfield::info_json`].
 * @param {string} value
 * @returns {string}
 */
export function dist_info(value) {
    let deferred2_0;
    let deferred2_1;
    try {
        const ptr0 = passStringToWasm0(value, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ret = wasm.dist_info(ptr0, len0);
        deferred2_0 = ret[0];
        deferred2_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
    }
}

/**
 * #1235: a distribution field's preview curve as SVG (empty when the value
 * is no distribution).
 * @param {string} value
 * @param {string} primary
 * @param {number} width
 * @param {number} height
 * @returns {string}
 */
export function dist_preview(value, primary, width, height) {
    let deferred3_0;
    let deferred3_1;
    try {
        const ptr0 = passStringToWasm0(value, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(primary, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ret = wasm.dist_preview(ptr0, len0, ptr1, len1, width, height);
        deferred3_0 = ret[0];
        deferred3_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred3_0, deferred3_1, 1);
    }
}

/**
 * A `::FORM`'s fields (#683, [`crate::form::fields_json`]): `rows_json` =
 * the form query's rows (a JSON array of objects, as DuckDB-Wasm returns
 * them), `key_col` = the `::FORM` column's name (the variable). Returns
 * `{"fields": […], "default": "<json text>", "issues": […]}`.
 * @param {string} rows_json
 * @param {string} key_col
 * @returns {string}
 */
export function form_fields(rows_json, key_col) {
    let deferred3_0;
    let deferred3_1;
    try {
        const ptr0 = passStringToWasm0(rows_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(key_col, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ret = wasm.form_fields(ptr0, len0, ptr1, len1);
        deferred3_0 = ret[0];
        deferred3_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred3_0, deferred3_1, 1);
    }
}

/**
 * Format an ISO date (`2026-10-15[ 12:00:00]`) in a dashboard locale;
 * other text is returned unchanged.
 * @param {string} iso
 * @param {string} locale
 * @returns {string}
 */
export function format_date_locale(iso, locale) {
    let deferred3_0;
    let deferred3_1;
    try {
        const ptr0 = passStringToWasm0(iso, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(locale, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ret = wasm.format_date_locale(ptr0, len0, ptr1, len1);
        deferred3_0 = ret[0];
        deferred3_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred3_0, deferred3_1, 1);
    }
}

/**
 * Format a KPI / table number exactly like the headless renderer
 * (see [`crate::format::format_number`]). `fmt` is a role token
 * (`METRIC`/`MONEY`/`PERCENT`/`COMPACT` or an alias).
 * @param {number} value
 * @param {string} fmt
 * @returns {string}
 */
export function format_number(value, fmt) {
    let deferred2_0;
    let deferred2_1;
    try {
        const ptr0 = passStringToWasm0(fmt, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ret = wasm.format_number(value, ptr0, len0);
        deferred2_0 = ret[0];
        deferred2_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
    }
}

/**
 * [`format_number`] in a dashboard locale (`de-DE`, …; "" = en-US).
 * @param {number} value
 * @param {string} fmt
 * @param {string} locale
 * @returns {string}
 */
export function format_number_locale(value, fmt, locale) {
    let deferred3_0;
    let deferred3_1;
    try {
        const ptr0 = passStringToWasm0(fmt, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(locale, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ret = wasm.format_number_locale(value, ptr0, len0, ptr1, len1);
        deferred3_0 = ret[0];
        deferred3_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred3_0, deferred3_1, 1);
    }
}

/**
 * A readable header for a raw column name ([`crate::table::human_header`]).
 * @param {string} raw
 * @returns {string}
 */
export function human_header(raw) {
    let deferred2_0;
    let deferred2_1;
    try {
        const ptr0 = passStringToWasm0(raw, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ret = wasm.human_header(ptr0, len0);
        deferred2_0 = ret[0];
        deferred2_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
    }
}

/**
 * A KPI tile's change and goal texts — the same as the headless tile
 * ([`crate::kpi`]). `req_json`: `{value, prev?, goal?, fmt, delta_format?,
 * lower_good?, locale?}` (numbers or numeric strings; `fmt` a metric token).
 * Returns `{delta: {up, good, arrow, pct, abs, text} | null, goal: {frac,
 * reached, text} | null, delta_format_ok}`.
 * @param {string} req_json
 * @returns {string}
 */
export function kpi_parts(req_json) {
    let deferred2_0;
    let deferred2_1;
    try {
        const ptr0 = passStringToWasm0(req_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ret = wasm.kpi_parts(ptr0, len0);
        deferred2_0 = ret[0];
        deferred2_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
    }
}

/**
 * One step of the lint `dashboard --check` runs, for the builder's *Check*
 * ([`crate::lint::step_json`]). The lint runs queries synchronously and
 * DuckDB-Wasm answers asynchronously, so it is resumable: call with the
 * answers so far (`known_json`, `{}` at first); while the result has
 * `done: false`, run each query in `need` in a fresh session, add its rows
 * or error to `known_json` and call again. `opts_json` = `{"design",
 * "strict"}`. Returns `{done, need, diagnostics, ok, summary}`, or
 * `{"error"}`.
 * @param {string} script
 * @param {string} known_json
 * @param {string} opts_json
 * @returns {string}
 */
export function lint_step(script, known_json, opts_json) {
    let deferred4_0;
    let deferred4_1;
    try {
        const ptr0 = passStringToWasm0(script, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(known_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ptr2 = passStringToWasm0(opts_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len2 = WASM_VECTOR_LEN;
        const ret = wasm.lint_step(ptr0, len0, ptr1, len1, ptr2, len2);
        deferred4_0 = ret[0];
        deferred4_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred4_0, deferred4_1, 1);
    }
}

/**
 * The window `[x0, x1, y0, y1]` a map panel shows before any zoom, in its
 * projected units (y up) — the UI zooms and pans from it and hands the
 * window back as the zoom. With the panel's `width` × `height` it is the
 * whole panel's window (legend and margins included), so the first zoom
 * step doesn't jump; with 0 × 0 it is the data's projected box.
 * @param {string} rows_json
 * @param {string} roles_json
 * @param {number} width
 * @param {number} height
 * @returns {string}
 */
export function map_bounds(rows_json, roles_json, width, height) {
    let deferred3_0;
    let deferred3_1;
    try {
        const ptr0 = passStringToWasm0(rows_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(roles_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ret = wasm.map_bounds(ptr0, len0, ptr1, len1, width, height);
        deferred3_0 = ret[0];
        deferred3_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred3_0, deferred3_1, 1);
    }
}

/**
 * The built-in boundary layers a panel needs that aren't registered yet,
 * as a JSON array (`["de-districts"]`): the UI fetches each from
 * `data/boundaries/<layer>.csv` and hands it to [`register_boundaries`]
 * before it renders the panel.
 * @param {string} rows_json
 * @param {string} roles_json
 * @returns {string}
 */
export function map_layers(rows_json, roles_json) {
    let deferred3_0;
    let deferred3_1;
    try {
        const ptr0 = passStringToWasm0(rows_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(roles_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ret = wasm.map_layers(ptr0, len0, ptr1, len1);
        deferred3_0 = ret[0];
        deferred3_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred3_0, deferred3_1, 1);
    }
}

/**
 * A small-multiples map's natural height at `width` (M3a-1, #644): its
 * panels at the data's aspect in the render's own column count, plus legend
 * and attribution room. 0 for any other panel (the UI then sizes it from
 * [`map_bounds`] as before).
 * @param {string} rows_json
 * @param {string} roles_json
 * @param {number} width
 * @returns {number}
 */
export function map_natural_height(rows_json, roles_json, width) {
    const ptr0 = passStringToWasm0(rows_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
    const len0 = WASM_VECTOR_LEN;
    const ptr1 = passStringToWasm0(roles_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
    const len1 = WASM_VECTOR_LEN;
    const ret = wasm.map_natural_height(ptr0, len0, ptr1, len1, width);
    return ret >>> 0;
}

/**
 * The tiles (`[[z, x, y], …]`) a `::MAPTILES` map drawn with `ctx` at
 * `width`×`height` (and `zoom_json`, as [`render_panel`]) needs that the
 * page hasn't handed in yet (#760): the page fetches each from its server's
 * `/api/tiles`, gives it to [`register_tile`] and renders again.
 * @param {string} rows_json
 * @param {string} roles_json
 * @param {number} width
 * @param {number} height
 * @param {string} ctx
 * @param {string} zoom_json
 * @returns {string}
 */
export function map_tiles(rows_json, roles_json, width, height, ctx, zoom_json) {
    let deferred5_0;
    let deferred5_1;
    try {
        const ptr0 = passStringToWasm0(rows_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(roles_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ptr2 = passStringToWasm0(ctx, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len2 = WASM_VECTOR_LEN;
        const ptr3 = passStringToWasm0(zoom_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len3 = WASM_VECTOR_LEN;
        const ret = wasm.map_tiles(ptr0, len0, ptr1, len1, width, height, ptr2, len2, ptr3, len3);
        deferred5_0 = ret[0];
        deferred5_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred5_0, deferred5_1, 1);
    }
}

/**
 * #1156: what to tell the viewer when `script` needs modules (`::REQUIRES`)
 * this build lacks; empty when it has them all.
 * @param {string} script
 * @returns {string}
 */
export function missing_modules(script) {
    let deferred2_0;
    let deferred2_1;
    try {
        const ptr0 = passStringToWasm0(script, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ret = wasm.missing_modules(ptr0, len0);
        deferred2_0 = ret[0];
        deferred2_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
    }
}

/**
 * @returns {string}
 */
export function module_assets() {
    let deferred1_0;
    let deferred1_1;
    try {
        const ret = wasm.module_assets();
        deferred1_0 = ret[0];
        deferred1_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
    }
}

/**
 * The role registry as JSON (see [`crate::roles::roles_json`]) — the browser
 * derives its role sets (inputs, metrics, layout directives, table formats)
 * from this instead of hard-coding them.
 * The SQL of a `::PAGED` table request (`page_json` = the same `page` object a
 * locked server receives) over the panel query `base`, with its values inlined
 * as escaped literals — so the browser's DuckDB runs exactly the query a
 * locked server would. Errors come back as `{"error": "…"}`.
 * @param {string} base
 * @param {string} page_json
 * @returns {string}
 */
export function page_sql(base, page_json) {
    let deferred3_0;
    let deferred3_1;
    try {
        const ptr0 = passStringToWasm0(base, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(page_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ret = wasm.page_sql(ptr0, len0, ptr1, len1);
        deferred3_0 = ret[0];
        deferred3_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred3_0, deferred3_1, 1);
    }
}

/**
 * Data extent `[x0, x1, y0, y1]` of a cartesian panel. Returns `[]` unless the
 * x axis is continuous/datetime.
 *
 * **Deprecated** — kept only for external callers of older bundles. The
 * browser UI now reads the rendered SVG root's `data-domain` (the trained,
 * expanded `x0 x1 y0 y1` domain written by ggplot-rs ≥ 0.16, present only
 * when both axes are continuous) and `data-flip`, plus the `zoomable` role
 * set from [`roles_json`]; those match what is actually drawn, which this
 * raw data extent does not.
 * @param {string} rows_json
 * @param {string} roles_json
 * @returns {string}
 */
export function panel_bounds(rows_json, roles_json) {
    let deferred3_0;
    let deferred3_1;
    try {
        const ptr0 = passStringToWasm0(rows_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(roles_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ret = wasm.panel_bounds(ptr0, len0, ptr1, len1);
        deferred3_0 = ret[0];
        deferred3_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred3_0, deferred3_1, 1);
    }
}

/**
 * A `::HEIGHT` value (#940) for the page: `{"px": n}`, `{"ratio": r}`
 * (height ÷ width) or `{"vh": share}`; `{}` when it isn't a height.
 * @param {string} spec
 * @returns {string}
 */
export function panel_height(spec) {
    let deferred2_0;
    let deferred2_1;
    try {
        const ptr0 = passStringToWasm0(spec, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ret = wasm.panel_height(ptr0, len0);
        deferred2_0 = ret[0];
        deferred2_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
    }
}

/**
 * Resolve a `::PERIOD` spec + the viewer's choice to the control's model and
 * the variables to bind ([`crate::period::resolve_json`]): `state_json` =
 * `{preset?, from?, to?, grain?, compare?, today?, column?}` (today = the
 * viewer's local `YYYY-MM-DD`, column = the ::PERIOD column's name). Returns
 * `{ok, errors, prefix, presets:[{id,label}], grains,
 * compares:[{id,label}], preset, grain, grain_auto, compare, from, to, today,
 * vars:{from,to,prev_from,prev_to,grain,compare,label,prev_label}}`.
 * @param {string} spec
 * @param {string} state_json
 * @returns {string}
 */
export function period_resolve(spec, state_json) {
    let deferred3_0;
    let deferred3_1;
    try {
        const ptr0 = passStringToWasm0(spec, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(state_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ret = wasm.period_resolve(ptr0, len0, ptr1, len1);
        deferred3_0 = ret[0];
        deferred3_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred3_0, deferred3_1, 1);
    }
}

/**
 * @param {string} script
 * @returns {string}
 */
export function plan(script) {
    let deferred2_0;
    let deferred2_1;
    try {
        const ptr0 = passStringToWasm0(script, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ret = wasm.plan(ptr0, len0);
        deferred2_0 = ret[0];
        deferred2_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
    }
}

/**
 * Register a built-in boundary layer from its CSV text (fetched by the
 * UI); returns its region count, or -1 when the name or text is bad.
 * @param {string} layer
 * @param {string} csv
 * @returns {number}
 */
export function register_boundaries(layer, csv) {
    const ptr0 = passStringToWasm0(layer, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
    const len0 = WASM_VECTOR_LEN;
    const ptr1 = passStringToWasm0(csv, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
    const len1 = WASM_VECTOR_LEN;
    const ret = wasm.register_boundaries(ptr0, len0, ptr1, len1);
    return ret;
}

/**
 * #1156 D5a: the registered modules' browser files to load
 * (`modules/<name>/<path>`), as a JSON array.
 * #1213 step 3: register a runtime plugin the page instantiated (no
 * imports), from its manifest JSON: `""` when registered, else why not.
 * Drawing calls go back through `globalThis.anofoxPlugins.call`.
 * @param {string} manifest_json
 * @returns {string}
 */
export function register_plugin(manifest_json) {
    let deferred2_0;
    let deferred2_1;
    try {
        const ptr0 = passStringToWasm0(manifest_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ret = wasm.register_plugin(ptr0, len0);
        deferred2_0 = ret[0];
        deferred2_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
    }
}

/**
 * Hand in tile `z/x/y` (PNG or JPEG bytes) fetched by the page; `false`
 * when it isn't one (nothing kept).
 * @param {number} z
 * @param {number} x
 * @param {number} y
 * @param {Uint8Array} bytes
 * @returns {boolean}
 */
export function register_tile(z, x, y, bytes) {
    const ptr0 = passArray8ToWasm0(bytes, wasm.__wbindgen_malloc);
    const len0 = WASM_VECTOR_LEN;
    const ret = wasm.register_tile(z, x, y, ptr0, len0);
    return ret !== 0;
}

/**
 * Render one table/KPI cell's inline chart — a `::SPARKLINE`/`::SPARKBAR`
 * series, cell-sized (no card chrome, no axes, no padding) — through the
 * same [`render_with_at`] fragment path the native `--svg`/static-HTML
 * table and KPI cells use (#419/#427), instead of the browser hand-drawing
 * its own SVG (#453/#454; owner rule #318: one renderer, ggplot-rs).
 * `rows_json`/`roles_json` as [`render_panel`] — one row per series point,
 * a `SPARKLINE`/`SPARKBAR` role per column (two columns, ref then cur, for
 * a comparison pair). Errors come back as a small error SVG.
 * @param {string} rows_json
 * @param {string} roles_json
 * @param {number} width
 * @param {number} height
 * @param {string} primary
 * @returns {string}
 */
export function render_cell(rows_json, roles_json, width, height, primary) {
    let deferred4_0;
    let deferred4_1;
    try {
        const ptr0 = passStringToWasm0(rows_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(roles_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ptr2 = passStringToWasm0(primary, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len2 = WASM_VECTOR_LEN;
        const ret = wasm.render_cell(ptr0, len0, ptr1, len1, width, height, ptr2, len2);
        deferred4_0 = ret[0];
        deferred4_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred4_0, deferred4_1, 1);
    }
}

/**
 * Render a contract plot call to SVG: `macro_name` = the planned
 * `contract.macro` (`anofox_plot_terms`, …), `rows_json` = the rows as a JSON
 * array (or JSON text of one — the `to_json(list(alias))` cell as DuckDB-Wasm
 * returns it), `args_json` = the named arguments as a JSON object keyed by
 * parameter name (the `json_object(…)` cell). Errors come back as a small
 * error SVG; a macro this build does not know yet renders as a note.
 * @param {string} macro_name
 * @param {string} rows_json
 * @param {string} args_json
 * @param {number} width
 * @param {number} height
 * @param {string} primary
 * @returns {string}
 */
export function render_contract(macro_name, rows_json, args_json, width, height, primary) {
    let deferred5_0;
    let deferred5_1;
    try {
        const ptr0 = passStringToWasm0(macro_name, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(rows_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ptr2 = passStringToWasm0(args_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len2 = WASM_VECTOR_LEN;
        const ptr3 = passStringToWasm0(primary, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len3 = WASM_VECTOR_LEN;
        const ret = wasm.render_contract(ptr0, len0, ptr1, len1, ptr2, len2, width, height, ptr3, len3);
        deferred5_0 = ret[0];
        deferred5_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred5_0, deferred5_1, 1);
    }
}

/**
 * [`render_panel`] for an edited `::DIAGRAM` (#682): its rows with
 * `graph_json` applied ([`crate::diagram_edit::apply`]) and `checks_json`
 * (from [`diagram_checks`], #699) drawn on its nodes / edges; a graph that
 * doesn't parse draws the rows as they are.
 * @param {string} rows_json
 * @param {string} roles_json
 * @param {string} graph_json
 * @param {string} checks_json
 * @param {number} width
 * @param {number} height
 * @param {string} primary
 * @returns {string}
 */
export function render_diagram_edit(rows_json, roles_json, graph_json, checks_json, width, height, primary) {
    let deferred6_0;
    let deferred6_1;
    try {
        const ptr0 = passStringToWasm0(rows_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(roles_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ptr2 = passStringToWasm0(graph_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len2 = WASM_VECTOR_LEN;
        const ptr3 = passStringToWasm0(checks_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len3 = WASM_VECTOR_LEN;
        const ptr4 = passStringToWasm0(primary, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len4 = WASM_VECTOR_LEN;
        const ret = wasm.render_diagram_edit(ptr0, len0, ptr1, len1, ptr2, len2, ptr3, len3, width, height, ptr4, len4);
        deferred6_0 = ret[0];
        deferred6_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred6_0, deferred6_1, 1);
    }
}

/**
 * Render a `::FIGURE` (#661, [`crate::figure`]): its cells composed into
 * one picture. `figure_json` = `{"figure": {"rows", "roles"}, "cells":
 * [{"rows", "roles", "name"}, …]}` — `figure` the `::FIGURE` statement's
 * own result (its options), each cell a chart statement's, as for
 * [`render_stack`]; `name` its `-- @name` (or null). Returns one SVG (an
 * error SVG on failure).
 * @param {string} figure_json
 * @param {number} width
 * @param {number} height
 * @param {string} primary
 * @returns {string}
 */
export function render_figure(figure_json, width, height, primary) {
    let deferred3_0;
    let deferred3_1;
    try {
        const ptr0 = passStringToWasm0(figure_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(primary, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ret = wasm.render_figure(ptr0, len0, width, height, ptr1, len1);
        deferred3_0 = ret[0];
        deferred3_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred3_0, deferred3_1, 1);
    }
}

/**
 * Render a pre-binned histogram (the caller already computed the bin
 * counts, e.g. Explore data's column profiler) — Explore data's card
 * histogram and the table's own column-stats row, #463 (owner rule #318
 * — ggplot-rs, not hand-drawn SVG). `values_json` = `[n0, n1, …]`;
 * `labels_json` = `""` for none, else a same-length JSON array of each
 * bar's own hover-tip text prefix (e.g. a bin's range). `fill_alpha` is
 * the bars' own fill opacity (`0.0` draws an outline only). Errors come
 * back as a small error SVG.
 * @param {string} values_json
 * @param {string} labels_json
 * @param {number} fill_alpha
 * @param {number} width
 * @param {number} height
 * @param {string} primary
 * @returns {string}
 */
export function render_mini_hist(values_json, labels_json, fill_alpha, width, height, primary) {
    let deferred4_0;
    let deferred4_1;
    try {
        const ptr0 = passStringToWasm0(values_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(labels_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ptr2 = passStringToWasm0(primary, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len2 = WASM_VECTOR_LEN;
        const ret = wasm.render_mini_hist(ptr0, len0, ptr1, len1, fill_alpha, width, height, ptr2, len2);
        deferred4_0 = ret[0];
        deferred4_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred4_0, deferred4_1, 1);
    }
}

/**
 * Two pre-binned histograms on one shared y scale, `a` as an outline,
 * `b` filled — Explore data's distribution-comparison overlay, #463.
 * `a_json`/`b_json` = `[n0, n1, …]`. Errors come back as a small error
 * SVG.
 * @param {string} a_json
 * @param {string} b_json
 * @param {number} width
 * @param {number} height
 * @param {string} primary
 * @returns {string}
 */
export function render_mini_overlay(a_json, b_json, width, height, primary) {
    let deferred4_0;
    let deferred4_1;
    try {
        const ptr0 = passStringToWasm0(a_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(b_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ptr2 = passStringToWasm0(primary, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len2 = WASM_VECTOR_LEN;
        const ret = wasm.render_mini_overlay(ptr0, len0, ptr1, len1, width, height, ptr2, len2);
        deferred4_0 = ret[0];
        deferred4_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred4_0, deferred4_1, 1);
    }
}

/**
 * Render one panel to SVG. `rows_json` = `[{ "c0": …, "c1": … }, …]` (a panel
 * query's `-json` result; bare `NaN`/`Infinity` tolerated); `roles_json` = the
 * panel's `roles` from [`plan`]; `primary` = brand colour `rrggbb` (or ""),
 * or a JSON render context `{"primary","theme","variant","locale"}` (see
 * [`RenderOptions::from_primary_arg`]);
 * `zoom_json` = `[x0, x1, y0, y1]` (or "" for auto-fit). Errors come back as a
 * small error SVG.
 * @param {string} rows_json
 * @param {string} roles_json
 * @param {number} width
 * @param {number} height
 * @param {string} primary
 * @param {string} zoom_json
 * @returns {string}
 */
export function render_panel(rows_json, roles_json, width, height, primary, zoom_json) {
    let deferred5_0;
    let deferred5_1;
    try {
        const ptr0 = passStringToWasm0(rows_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(roles_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ptr2 = passStringToWasm0(primary, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len2 = WASM_VECTOR_LEN;
        const ptr3 = passStringToWasm0(zoom_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len3 = WASM_VECTOR_LEN;
        const ret = wasm.render_panel(ptr0, len0, ptr1, len1, width, height, ptr2, len2, ptr3, len3);
        deferred5_0 = ret[0];
        deferred5_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred5_0, deferred5_1, 1);
    }
}

/**
 * Render a chart and the `::TRACK`s under it, lined up on one x axis
 * ([`crate::track::render_stack`]). `stack_json` =
 * `{"chart": {"rows", "roles"}, "tracks": [{"rows", "roles", "height"}, …]}`
 * — `rows` a panel query's `-json` text and `roles` its planned roles, as for
 * [`render_panel`]; a track `height` of 0 is its natural height. Returns a
 * JSON array of SVGs `[chart, track 1, …]`; on an error, the error SVG for
 * the chart and nothing for the tracks.
 * @param {string} stack_json
 * @param {number} width
 * @param {number} height
 * @param {string} primary
 * @param {string} zoom_json
 * @returns {string}
 */
export function render_stack(stack_json, width, height, primary, zoom_json) {
    let deferred4_0;
    let deferred4_1;
    try {
        const ptr0 = passStringToWasm0(stack_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(primary, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ptr2 = passStringToWasm0(zoom_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len2 = WASM_VECTOR_LEN;
        const ret = wasm.render_stack(ptr0, len0, width, height, ptr1, len1, ptr2, len2);
        deferred4_0 = ret[0];
        deferred4_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred4_0, deferred4_1, 1);
    }
}

/**
 * [`resolve_theme`] plus the dashboard's chrome directives as a JSON object
 * `{"title","brand","logo","favicon","locale"}` merged over it.
 * @param {string} spec
 * @param {string} chrome_json
 * @returns {string}
 */
export function resolve_dashboard_theme(spec, chrome_json) {
    let deferred3_0;
    let deferred3_1;
    try {
        const ptr0 = passStringToWasm0(spec, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(chrome_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ret = wasm.resolve_dashboard_theme(ptr0, len0, ptr1, len1);
        deferred3_0 = ret[0];
        deferred3_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred3_0, deferred3_1, 1);
    }
}

/**
 * Resolve a theme spec (a name, `a+b`, or JSON) to
 * `{"ok":true,"name","mode","light":{css,card,bg,brand,locale},"dark":{…}}`,
 * or `{"ok":false,"error":"…"}`.
 * @param {string} spec
 * @returns {string}
 */
export function resolve_theme(spec) {
    let deferred2_0;
    let deferred2_1;
    try {
        const ptr0 = passStringToWasm0(spec, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ret = wasm.resolve_theme(ptr0, len0);
        deferred2_0 = ret[0];
        deferred2_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
    }
}

/**
 * @returns {string}
 */
export function roles_json() {
    let deferred1_0;
    let deferred1_1;
    try {
        const ret = wasm.roles_json();
        deferred1_0 = ret[0];
        deferred1_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
    }
}

/**
 * The column profiles of a table (see [`crate::table::profile_column`]):
 * `spec_json` = `{"locale": "de-DE", "many": true, "cols": [{"name", "fmt",
 * "first", "lo", "hi", "values": [...]}]}` → a JSON array of profiles
 * (`head`, `numeric`, `label`, `dec`, `unit`, …) — the browser table and the
 * headless table read a column the same way. Errors: `{"error": "…"}`.
 * @param {string} spec_json
 * @returns {string}
 */
export function table_profile(spec_json) {
    let deferred2_0;
    let deferred2_1;
    try {
        const ptr0 = passStringToWasm0(spec_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ret = wasm.table_profile(ptr0, len0);
        deferred2_0 = ret[0];
        deferred2_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
    }
}

/**
 * Parse `::THRESHOLDS` rules (a panel's, or a table directive's `column:
 * rules | …`) for the browser — see [`crate::thresholds::table_json`].
 * @param {string} spec
 * @returns {string}
 */
export function threshold_rules(spec) {
    let deferred2_0;
    let deferred2_1;
    try {
        const ptr0 = passStringToWasm0(spec, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ret = wasm.threshold_rules(ptr0, len0);
        deferred2_0 = ret[0];
        deferred2_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred2_0, deferred2_1, 1);
    }
}

/**
 * #751: fill a chart tooltip template (`::TOOLTIP_FORMAT` /
 * `::TOOLTIP_HEADER`) — `fields_json` `{name: value}` from the hovered
 * mark's row, `defaults_json` `{name: format}` (the panel's `::YFORMAT` for
 * `y`, `::XFORMAT` for `x`). Plain text; the caller sets it as textContent.
 * @param {string} template
 * @param {string} fields_json
 * @param {string} defaults_json
 * @param {string} locale
 * @returns {string}
 */
export function tooltip_fill(template, fields_json, defaults_json, locale) {
    let deferred5_0;
    let deferred5_1;
    try {
        const ptr0 = passStringToWasm0(template, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ptr1 = passStringToWasm0(fields_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len1 = WASM_VECTOR_LEN;
        const ptr2 = passStringToWasm0(defaults_json, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len2 = WASM_VECTOR_LEN;
        const ptr3 = passStringToWasm0(locale, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len3 = WASM_VECTOR_LEN;
        const ret = wasm.tooltip_fill(ptr0, len0, ptr1, len1, ptr2, len2, ptr3, len3);
        deferred5_0 = ret[0];
        deferred5_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred5_0, deferred5_1, 1);
    }
}

/**
 * Plan a dashboard script into JSON:
 * `[{ "setup": bool, "sql": string, "roles": [[colIdx, "ROLE", name], …],
 *    "contract": null | {"macro": name, "rows": k, "args": k+1,
 *                        "groups": [[colIdx, name], …]},
 *    "view": null | {"group": idx, "alt": n, "marker": bool, "id": string,
 *                     "label": string?, "placement": "row"|"header"},
 *    "show_if": [condStmtIdx, …],
 *    "step": null | {"group": idx, "index": n, "marker": bool,
 *                     "var": string, "label": string?},
 *    "figure": null | figureStmtIdx,
 *    "draw": null | n, "place": null | {"at": "page"|"section"|"panel", "bar": n, "target": null | panelIdx} }]`
 * (#214, #515, #516, #661). `draw` (#950, only under `-- @inputs auto`): this
 * statement's position in the draw order; `place`: an input moved there, and
 * the bar it shares with the other inputs of the same `bar` number, and
 * for `panel`, the panel whose title that bar goes into.
 * The caller runs each `sql` through DuckDB-Wasm (setup statements for effect,
 * panels with `-json`) and passes the rows back to [`render_panel`] — or, for
 * a contract plot call (`SELECT anofox_plot_terms(t) FROM … t`, see
 * [`sql::contract_call`]), each result row's `c{rows}` / `c{args}` cells to
 * [`render_contract`].
 * The build version ([`crate::BUILD_VERSION`]) for the sidebar footer.
 * @returns {string}
 */
export function version() {
    let deferred1_0;
    let deferred1_1;
    try {
        const ret = wasm.version();
        deferred1_0 = ret[0];
        deferred1_1 = ret[1];
        return getStringFromWasm0(ret[0], ret[1]);
    } finally {
        wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
    }
}
function __wbg_get_imports() {
    const import0 = {
        __proto__: null,
        __wbg___wbindgen_string_get_0380ccaa2f57f0d9: function(arg0, arg1) {
            const obj = arg1;
            const ret = typeof(obj) === 'string' ? obj : undefined;
            var ptr1 = isLikeNone(ret) ? 0 : passStringToWasm0(ret, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
            var len1 = WASM_VECTOR_LEN;
            getDataViewMemory0().setInt32(arg0 + 4 * 1, len1, true);
            getDataViewMemory0().setInt32(arg0 + 4 * 0, ptr1, true);
        },
        __wbg___wbindgen_throw_41e9ee4f547fc59a: function(arg0, arg1) {
            throw new Error(getStringFromWasm0(arg0, arg1));
        },
        __wbg_call_9d7548f49fdef5ed: function() { return handleError(function (arg0, arg1, arg2, arg3, arg4, arg5, arg6) {
            const ret = anofoxPlugins.call(getStringFromWasm0(arg1, arg2), getStringFromWasm0(arg3, arg4), getStringFromWasm0(arg5, arg6));
            const ptr1 = passStringToWasm0(ret, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
            const len1 = WASM_VECTOR_LEN;
            getDataViewMemory0().setInt32(arg0 + 4 * 1, len1, true);
            getDataViewMemory0().setInt32(arg0 + 4 * 0, ptr1, true);
        }, arguments); },
        __wbindgen_init_externref_table: function() {
            const table = wasm.__wbindgen_externrefs;
            const offset = table.grow(4);
            table.set(0, undefined);
            table.set(offset + 0, undefined);
            table.set(offset + 1, null);
            table.set(offset + 2, true);
            table.set(offset + 3, false);
        },
    };
    return {
        __proto__: null,
        "./anofox_visualization_bg.js": import0,
    };
}

const AskSessionFinalization = (typeof FinalizationRegistry === 'undefined')
    ? { register: () => {}, unregister: () => {} }
    : new FinalizationRegistry(ptr => wasm.__wbg_asksession_free(ptr, 1));

function addToExternrefTable0(obj) {
    const idx = wasm.__externref_table_alloc();
    wasm.__wbindgen_externrefs.set(idx, obj);
    return idx;
}

let cachedDataViewMemory0 = null;
function getDataViewMemory0() {
    if (cachedDataViewMemory0 === null || cachedDataViewMemory0.buffer.detached === true || (cachedDataViewMemory0.buffer.detached === undefined && cachedDataViewMemory0.buffer !== wasm.memory.buffer)) {
        cachedDataViewMemory0 = new DataView(wasm.memory.buffer);
    }
    return cachedDataViewMemory0;
}

function getStringFromWasm0(ptr, len) {
    return decodeText(ptr >>> 0, len);
}

let cachedUint8ArrayMemory0 = null;
function getUint8ArrayMemory0() {
    if (cachedUint8ArrayMemory0 === null || cachedUint8ArrayMemory0.byteLength === 0) {
        cachedUint8ArrayMemory0 = new Uint8Array(wasm.memory.buffer);
    }
    return cachedUint8ArrayMemory0;
}

function handleError(f, args) {
    try {
        return f.apply(this, args);
    } catch (e) {
        const idx = addToExternrefTable0(e);
        wasm.__wbindgen_exn_store(idx);
    }
}

function isLikeNone(x) {
    return x === undefined || x === null;
}

function passArray8ToWasm0(arg, malloc) {
    const ptr = malloc(arg.length * 1, 1) >>> 0;
    getUint8ArrayMemory0().set(arg, ptr / 1);
    WASM_VECTOR_LEN = arg.length;
    return ptr;
}

function passStringToWasm0(arg, malloc, realloc) {
    if (realloc === undefined) {
        const buf = cachedTextEncoder.encode(arg);
        const ptr = malloc(buf.length, 1) >>> 0;
        getUint8ArrayMemory0().subarray(ptr, ptr + buf.length).set(buf);
        WASM_VECTOR_LEN = buf.length;
        return ptr;
    }

    let len = arg.length;
    let ptr = malloc(len, 1) >>> 0;

    const mem = getUint8ArrayMemory0();

    let offset = 0;

    for (; offset < len; offset++) {
        const code = arg.charCodeAt(offset);
        if (code > 0x7F) break;
        mem[ptr + offset] = code;
    }
    if (offset !== len) {
        if (offset !== 0) {
            arg = arg.slice(offset);
        }
        ptr = realloc(ptr, len, len = offset + arg.length * 3, 1) >>> 0;
        const view = getUint8ArrayMemory0().subarray(ptr + offset, ptr + len);
        const ret = cachedTextEncoder.encodeInto(arg, view);

        offset += ret.written;
        ptr = realloc(ptr, len, offset, 1) >>> 0;
    }

    WASM_VECTOR_LEN = offset;
    return ptr;
}

let cachedTextDecoder = new TextDecoder('utf-8', { ignoreBOM: true, fatal: true });
cachedTextDecoder.decode();
const MAX_SAFARI_DECODE_BYTES = 2146435072;
let numBytesDecoded = 0;
function decodeText(ptr, len) {
    numBytesDecoded += len;
    if (numBytesDecoded >= MAX_SAFARI_DECODE_BYTES) {
        cachedTextDecoder = new TextDecoder('utf-8', { ignoreBOM: true, fatal: true });
        cachedTextDecoder.decode();
        numBytesDecoded = len;
    }
    return cachedTextDecoder.decode(getUint8ArrayMemory0().subarray(ptr, ptr + len));
}

const cachedTextEncoder = new TextEncoder();

if (!('encodeInto' in cachedTextEncoder)) {
    cachedTextEncoder.encodeInto = function (arg, view) {
        const buf = cachedTextEncoder.encode(arg);
        view.set(buf);
        return {
            read: arg.length,
            written: buf.length
        };
    };
}

let WASM_VECTOR_LEN = 0;

let wasmModule, wasmInstance, wasm;
function __wbg_finalize_init(instance, module) {
    wasmInstance = instance;
    wasm = instance.exports;
    wasmModule = module;
    cachedDataViewMemory0 = null;
    cachedUint8ArrayMemory0 = null;
    wasm.__wbindgen_start();
    return wasm;
}

async function __wbg_load(module, imports) {
    if (typeof Response === 'function' && module instanceof Response) {
        if (!module.ok) {
            throw new Error(`failed to fetch Wasm: ${module.status} ${module.statusText} fetching '${module.url}'`);
        }

        if (typeof WebAssembly.instantiateStreaming === 'function') {
            try {
                return await WebAssembly.instantiateStreaming(module, imports);
            } catch (e) {
                const validResponse = expectedResponseType(module.type);

                if (validResponse && module.headers.get('Content-Type') !== 'application/wasm') {
                    console.warn("`WebAssembly.instantiateStreaming` failed because your server does not serve Wasm with `application/wasm` MIME type. Falling back to `WebAssembly.instantiate` which is slower. Original error:\n", e);

                } else { throw e; }
            }
        }

        const bytes = await module.arrayBuffer();
        return await WebAssembly.instantiate(bytes, imports);
    } else {
        const instance = await WebAssembly.instantiate(module, imports);

        if (instance instanceof WebAssembly.Instance) {
            return { instance, module };
        } else {
            return instance;
        }
    }

    function expectedResponseType(type) {
        switch (type) {
            case 'basic': case 'cors': case 'default': return true;
        }
        return false;
    }
}

function initSync(module) {
    if (wasm !== undefined) return wasm;


    if (module !== undefined) {
        if (Object.getPrototypeOf(module) === Object.prototype) {
            ({module} = module)
        } else {
            console.warn('using deprecated parameters for `initSync()`; pass a single object instead')
        }
    }

    const imports = __wbg_get_imports();
    if (!(module instanceof WebAssembly.Module)) {
        module = new WebAssembly.Module(module);
    }
    const instance = new WebAssembly.Instance(module, imports);
    return __wbg_finalize_init(instance, module);
}

async function __wbg_init(module_or_path) {
    if (wasm !== undefined) return wasm;


    if (module_or_path !== undefined) {
        if (Object.getPrototypeOf(module_or_path) === Object.prototype) {
            ({module_or_path} = module_or_path)
        } else {
            console.warn('using deprecated parameters for the initialization function; pass a single object instead')
        }
    }

    if (module_or_path === undefined) {
        module_or_path = new URL('anofox_visualization_bg.wasm', import.meta.url);
    }
    const imports = __wbg_get_imports();

    if (typeof module_or_path === 'string' || (typeof Request === 'function' && module_or_path instanceof Request) || (typeof URL === 'function' && module_or_path instanceof URL)) {
        module_or_path = fetch(module_or_path);
    }

    const { instance, module } = await __wbg_load(await module_or_path, imports);

    return __wbg_finalize_init(instance, module);
}

export { initSync, __wbg_init as default };
