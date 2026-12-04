/* tslint:disable */
/* eslint-disable */

/**
 * Ask in the builder (#195 M2-5): one conversation about the dashboard on
 * the page ([`crate::host::ask::session::Session`] — the server's own tool
 * checks, masking, caps and citation check). `web/assist.js` runs the loop
 * and the model calls; the page runs each panel read. Every method returns
 * JSON (`{ok}` / `{error}` where it can fail); a panic gives `{error}`.
 */
export class AskSession {
    free(): void;
    [Symbol.dispose](): void;
    answer(input_json: string): string;
    begin(view_json: string, question: string): string;
    catalog(hidden_json: string): string;
    limits(): string;
    list_panels(input_json: string): string;
    constructor(script: string);
    option_panels(input_json: string): string;
    panel_error(id: number, error: string): string;
    panel_request(input_json: string, options_json: string): string;
    panel_result(id: number, rows_json: string): string;
    system(): string;
    tools(): string;
}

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
 */
export function dashboard_meta(script: string): string;

/**
 * A `::DIAGRAM_CHECK` statement's rows as the edited graph's problems
 * (#699): `[{node, from, to, status, message}]` — `node` for a node,
 * `from`/`to` for an edge, all three null for the whole graph.
 */
export function diagram_checks(rows_json: string, target_col: string): string;

/**
 * `::DIAGRAM` edit mode (#682, [`crate::diagram_edit`]): the graph a
 * diagram's rows draw, `{"nodes": [{id, type, label}], "edges": [{from,
 * to}]}` (`rows_json` / `roles_json` as [`render_panel`]).
 */
export function diagram_graph(rows_json: string, roles_json: string): string;

/**
 * A `::DIAGRAM_PALETTE` statement's rows as the node types an editable
 * diagram may add (#682): `[{type, label, connects_to: […]}]`.
 */
export function diagram_palette(rows_json: string, kind_col: string): string;

/**
 * #1235: a likely value and a 90 % range turned into the family's
 * parameters — see [`crate::distfield::from_range_json`].
 */
export function dist_from_range(family: string, likely: number, lo: number, hi: number): string;

/**
 * #1235: a distribution field's value (its JSON object, or a text such as
 * `'Beta(2, 3)'`) checked and summarised — see [`crate::distfield::info_json`].
 */
export function dist_info(value: string): string;

/**
 * #1235: a distribution field's preview curve as SVG (empty when the value
 * is no distribution).
 */
export function dist_preview(value: string, primary: string, width: number, height: number): string;

/**
 * A `::FORM`'s fields (#683, [`crate::form::fields_json`]): `rows_json` =
 * the form query's rows (a JSON array of objects, as DuckDB-Wasm returns
 * them), `key_col` = the `::FORM` column's name (the variable). Returns
 * `{"fields": […], "default": "<json text>", "issues": […]}`.
 */
export function form_fields(rows_json: string, key_col: string): string;

/**
 * Format an ISO date (`2026-10-15[ 12:00:00]`) in a dashboard locale;
 * other text is returned unchanged.
 */
export function format_date_locale(iso: string, locale: string): string;

/**
 * Format a KPI / table number exactly like the headless renderer
 * (see [`crate::format::format_number`]). `fmt` is a role token
 * (`METRIC`/`MONEY`/`PERCENT`/`COMPACT` or an alias).
 */
export function format_number(value: number, fmt: string): string;

/**
 * [`format_number`] in a dashboard locale (`de-DE`, …; "" = en-US).
 */
export function format_number_locale(value: number, fmt: string, locale: string): string;

/**
 * A readable header for a raw column name ([`crate::table::human_header`]).
 */
export function human_header(raw: string): string;

/**
 * A KPI tile's change and goal texts — the same as the headless tile
 * ([`crate::kpi`]). `req_json`: `{value, prev?, goal?, fmt, delta_format?,
 * lower_good?, locale?}` (numbers or numeric strings; `fmt` a metric token).
 * Returns `{delta: {up, good, arrow, pct, abs, text} | null, goal: {frac,
 * reached, text} | null, delta_format_ok}`.
 */
export function kpi_parts(req_json: string): string;

/**
 * One step of the lint `dashboard --check` runs, for the builder's *Check*
 * ([`crate::lint::step_json`]). The lint runs queries synchronously and
 * DuckDB-Wasm answers asynchronously, so it is resumable: call with the
 * answers so far (`known_json`, `{}` at first); while the result has
 * `done: false`, run each query in `need` in a fresh session, add its rows
 * or error to `known_json` and call again. `opts_json` = `{"design",
 * "strict"}`. Returns `{done, need, diagnostics, ok, summary}`, or
 * `{"error"}`.
 */
export function lint_step(script: string, known_json: string, opts_json: string): string;

/**
 * The window `[x0, x1, y0, y1]` a map panel shows before any zoom, in its
 * projected units (y up) — the UI zooms and pans from it and hands the
 * window back as the zoom. With the panel's `width` × `height` it is the
 * whole panel's window (legend and margins included), so the first zoom
 * step doesn't jump; with 0 × 0 it is the data's projected box.
 */
export function map_bounds(rows_json: string, roles_json: string, width: number, height: number): string;

/**
 * The built-in boundary layers a panel needs that aren't registered yet,
 * as a JSON array (`["de-districts"]`): the UI fetches each from
 * `data/boundaries/<layer>.csv` and hands it to [`register_boundaries`]
 * before it renders the panel.
 */
export function map_layers(rows_json: string, roles_json: string): string;

/**
 * A small-multiples map's natural height at `width` (M3a-1, #644): its
 * panels at the data's aspect in the render's own column count, plus legend
 * and attribution room. 0 for any other panel (the UI then sizes it from
 * [`map_bounds`] as before).
 */
export function map_natural_height(rows_json: string, roles_json: string, width: number): number;

/**
 * The tiles (`[[z, x, y], …]`) a `::MAPTILES` map drawn with `ctx` at
 * `width`×`height` (and `zoom_json`, as [`render_panel`]) needs that the
 * page hasn't handed in yet (#760): the page fetches each from its server's
 * `/api/tiles`, gives it to [`register_tile`] and renders again.
 */
export function map_tiles(rows_json: string, roles_json: string, width: number, height: number, ctx: string, zoom_json: string): string;

/**
 * #1156: what to tell the viewer when `script` needs modules (`::REQUIRES`)
 * this build lacks; empty when it has them all.
 */
export function missing_modules(script: string): string;

export function module_assets(): string;

/**
 * The role registry as JSON (see [`crate::roles::roles_json`]) — the browser
 * derives its role sets (inputs, metrics, layout directives, table formats)
 * from this instead of hard-coding them.
 * The SQL of a `::PAGED` table request (`page_json` = the same `page` object a
 * locked server receives) over the panel query `base`, with its values inlined
 * as escaped literals — so the browser's DuckDB runs exactly the query a
 * locked server would. Errors come back as `{"error": "…"}`.
 */
export function page_sql(base: string, page_json: string): string;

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
 */
export function panel_bounds(rows_json: string, roles_json: string): string;

/**
 * A `::HEIGHT` value (#940) for the page: `{"px": n}`, `{"ratio": r}`
 * (height ÷ width) or `{"vh": share}`; `{}` when it isn't a height.
 */
export function panel_height(spec: string): string;

/**
 * Resolve a `::PERIOD` spec + the viewer's choice to the control's model and
 * the variables to bind ([`crate::period::resolve_json`]): `state_json` =
 * `{preset?, from?, to?, grain?, compare?, today?, column?}` (today = the
 * viewer's local `YYYY-MM-DD`, column = the ::PERIOD column's name). Returns
 * `{ok, errors, prefix, presets:[{id,label}], grains,
 * compares:[{id,label}], preset, grain, grain_auto, compare, from, to, today,
 * vars:{from,to,prev_from,prev_to,grain,compare,label,prev_label}}`.
 */
export function period_resolve(spec: string, state_json: string): string;

export function plan(script: string): string;

/**
 * Register a built-in boundary layer from its CSV text (fetched by the
 * UI); returns its region count, or -1 when the name or text is bad.
 */
export function register_boundaries(layer: string, csv: string): number;

/**
 * #1156 D5a: the registered modules' browser files to load
 * (`modules/<name>/<path>`), as a JSON array.
 * #1213 step 3: register a runtime plugin the page instantiated (no
 * imports), from its manifest JSON: `""` when registered, else why not.
 * Drawing calls go back through `globalThis.anofoxPlugins.call`.
 */
export function register_plugin(manifest_json: string): string;

/**
 * Hand in tile `z/x/y` (PNG or JPEG bytes) fetched by the page; `false`
 * when it isn't one (nothing kept).
 */
export function register_tile(z: number, x: number, y: number, bytes: Uint8Array): boolean;

/**
 * Render one table/KPI cell's inline chart — a `::SPARKLINE`/`::SPARKBAR`
 * series, cell-sized (no card chrome, no axes, no padding) — through the
 * same [`render_with_at`] fragment path the native `--svg`/static-HTML
 * table and KPI cells use (#419/#427), instead of the browser hand-drawing
 * its own SVG (#453/#454; owner rule #318: one renderer, ggplot-rs).
 * `rows_json`/`roles_json` as [`render_panel`] — one row per series point,
 * a `SPARKLINE`/`SPARKBAR` role per column (two columns, ref then cur, for
 * a comparison pair). Errors come back as a small error SVG.
 */
export function render_cell(rows_json: string, roles_json: string, width: number, height: number, primary: string): string;

/**
 * Render a contract plot call to SVG: `macro_name` = the planned
 * `contract.macro` (`anofox_plot_terms`, …), `rows_json` = the rows as a JSON
 * array (or JSON text of one — the `to_json(list(alias))` cell as DuckDB-Wasm
 * returns it), `args_json` = the named arguments as a JSON object keyed by
 * parameter name (the `json_object(…)` cell). Errors come back as a small
 * error SVG; a macro this build does not know yet renders as a note.
 */
export function render_contract(macro_name: string, rows_json: string, args_json: string, width: number, height: number, primary: string): string;

/**
 * [`render_panel`] for an edited `::DIAGRAM` (#682): its rows with
 * `graph_json` applied ([`crate::diagram_edit::apply`]) and `checks_json`
 * (from [`diagram_checks`], #699) drawn on its nodes / edges; a graph that
 * doesn't parse draws the rows as they are.
 */
export function render_diagram_edit(rows_json: string, roles_json: string, graph_json: string, checks_json: string, width: number, height: number, primary: string): string;

/**
 * Render a `::FIGURE` (#661, [`crate::figure`]): its cells composed into
 * one picture. `figure_json` = `{"figure": {"rows", "roles"}, "cells":
 * [{"rows", "roles", "name"}, …]}` — `figure` the `::FIGURE` statement's
 * own result (its options), each cell a chart statement's, as for
 * [`render_stack`]; `name` its `-- @name` (or null). Returns one SVG (an
 * error SVG on failure).
 */
export function render_figure(figure_json: string, width: number, height: number, primary: string): string;

/**
 * Render a pre-binned histogram (the caller already computed the bin
 * counts, e.g. Explore data's column profiler) — Explore data's card
 * histogram and the table's own column-stats row, #463 (owner rule #318
 * — ggplot-rs, not hand-drawn SVG). `values_json` = `[n0, n1, …]`;
 * `labels_json` = `""` for none, else a same-length JSON array of each
 * bar's own hover-tip text prefix (e.g. a bin's range). `fill_alpha` is
 * the bars' own fill opacity (`0.0` draws an outline only). Errors come
 * back as a small error SVG.
 */
export function render_mini_hist(values_json: string, labels_json: string, fill_alpha: number, width: number, height: number, primary: string): string;

/**
 * Two pre-binned histograms on one shared y scale, `a` as an outline,
 * `b` filled — Explore data's distribution-comparison overlay, #463.
 * `a_json`/`b_json` = `[n0, n1, …]`. Errors come back as a small error
 * SVG.
 */
export function render_mini_overlay(a_json: string, b_json: string, width: number, height: number, primary: string): string;

/**
 * Render one panel to SVG. `rows_json` = `[{ "c0": …, "c1": … }, …]` (a panel
 * query's `-json` result; bare `NaN`/`Infinity` tolerated); `roles_json` = the
 * panel's `roles` from [`plan`]; `primary` = brand colour `rrggbb` (or ""),
 * or a JSON render context `{"primary","theme","variant","locale"}` (see
 * [`RenderOptions::from_primary_arg`]);
 * `zoom_json` = `[x0, x1, y0, y1]` (or "" for auto-fit). Errors come back as a
 * small error SVG.
 */
export function render_panel(rows_json: string, roles_json: string, width: number, height: number, primary: string, zoom_json: string): string;

/**
 * Render a chart and the `::TRACK`s under it, lined up on one x axis
 * ([`crate::track::render_stack`]). `stack_json` =
 * `{"chart": {"rows", "roles"}, "tracks": [{"rows", "roles", "height"}, …]}`
 * — `rows` a panel query's `-json` text and `roles` its planned roles, as for
 * [`render_panel`]; a track `height` of 0 is its natural height. Returns a
 * JSON array of SVGs `[chart, track 1, …]`; on an error, the error SVG for
 * the chart and nothing for the tracks.
 */
export function render_stack(stack_json: string, width: number, height: number, primary: string, zoom_json: string): string;

/**
 * [`resolve_theme`] plus the dashboard's chrome directives as a JSON object
 * `{"title","brand","logo","favicon","locale"}` merged over it.
 */
export function resolve_dashboard_theme(spec: string, chrome_json: string): string;

/**
 * Resolve a theme spec (a name, `a+b`, or JSON) to
 * `{"ok":true,"name","mode","light":{css,card,bg,brand,locale},"dark":{…}}`,
 * or `{"ok":false,"error":"…"}`.
 */
export function resolve_theme(spec: string): string;

export function roles_json(): string;

/**
 * The column profiles of a table (see [`crate::table::profile_column`]):
 * `spec_json` = `{"locale": "de-DE", "many": true, "cols": [{"name", "fmt",
 * "first", "lo", "hi", "values": [...]}]}` → a JSON array of profiles
 * (`head`, `numeric`, `label`, `dec`, `unit`, …) — the browser table and the
 * headless table read a column the same way. Errors: `{"error": "…"}`.
 */
export function table_profile(spec_json: string): string;

/**
 * Parse `::THRESHOLDS` rules (a panel's, or a table directive's `column:
 * rules | …`) for the browser — see [`crate::thresholds::table_json`].
 */
export function threshold_rules(spec: string): string;

/**
 * #751: fill a chart tooltip template (`::TOOLTIP_FORMAT` /
 * `::TOOLTIP_HEADER`) — `fields_json` `{name: value}` from the hovered
 * mark's row, `defaults_json` `{name: format}` (the panel's `::YFORMAT` for
 * `y`, `::XFORMAT` for `x`). Plain text; the caller sets it as textContent.
 */
export function tooltip_fill(template: string, fields_json: string, defaults_json: string, locale: string): string;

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
 */
export function version(): string;

export type InitInput = RequestInfo | URL | Response | BufferSource | WebAssembly.Module;

export interface InitOutput {
    readonly memory: WebAssembly.Memory;
    readonly __wbg_asksession_free: (a: number, b: number) => void;
    readonly asksession_answer: (a: number, b: number, c: number) => [number, number];
    readonly asksession_begin: (a: number, b: number, c: number, d: number, e: number) => [number, number];
    readonly asksession_catalog: (a: number, b: number, c: number) => [number, number];
    readonly asksession_limits: (a: number) => [number, number];
    readonly asksession_list_panels: (a: number, b: number, c: number) => [number, number];
    readonly asksession_new: (a: number, b: number) => number;
    readonly asksession_option_panels: (a: number, b: number, c: number) => [number, number];
    readonly asksession_panel_error: (a: number, b: number, c: number, d: number) => [number, number];
    readonly asksession_panel_request: (a: number, b: number, c: number, d: number, e: number) => [number, number];
    readonly asksession_panel_result: (a: number, b: number, c: number, d: number) => [number, number];
    readonly asksession_system: (a: number) => [number, number];
    readonly asksession_tools: (a: number) => [number, number];
    readonly dashboard_meta: (a: number, b: number) => [number, number];
    readonly diagram_checks: (a: number, b: number, c: number, d: number) => [number, number];
    readonly diagram_graph: (a: number, b: number, c: number, d: number) => [number, number];
    readonly diagram_palette: (a: number, b: number, c: number, d: number) => [number, number];
    readonly dist_from_range: (a: number, b: number, c: number, d: number, e: number) => [number, number];
    readonly dist_info: (a: number, b: number) => [number, number];
    readonly dist_preview: (a: number, b: number, c: number, d: number, e: number, f: number) => [number, number];
    readonly form_fields: (a: number, b: number, c: number, d: number) => [number, number];
    readonly format_date_locale: (a: number, b: number, c: number, d: number) => [number, number];
    readonly format_number: (a: number, b: number, c: number) => [number, number];
    readonly format_number_locale: (a: number, b: number, c: number, d: number, e: number) => [number, number];
    readonly human_header: (a: number, b: number) => [number, number];
    readonly kpi_parts: (a: number, b: number) => [number, number];
    readonly lint_step: (a: number, b: number, c: number, d: number, e: number, f: number) => [number, number];
    readonly map_bounds: (a: number, b: number, c: number, d: number, e: number, f: number) => [number, number];
    readonly map_layers: (a: number, b: number, c: number, d: number) => [number, number];
    readonly map_natural_height: (a: number, b: number, c: number, d: number, e: number) => number;
    readonly map_tiles: (a: number, b: number, c: number, d: number, e: number, f: number, g: number, h: number, i: number, j: number) => [number, number];
    readonly missing_modules: (a: number, b: number) => [number, number];
    readonly module_assets: () => [number, number];
    readonly page_sql: (a: number, b: number, c: number, d: number) => [number, number];
    readonly panel_bounds: (a: number, b: number, c: number, d: number) => [number, number];
    readonly panel_height: (a: number, b: number) => [number, number];
    readonly period_resolve: (a: number, b: number, c: number, d: number) => [number, number];
    readonly plan: (a: number, b: number) => [number, number];
    readonly register_boundaries: (a: number, b: number, c: number, d: number) => number;
    readonly register_plugin: (a: number, b: number) => [number, number];
    readonly register_tile: (a: number, b: number, c: number, d: number, e: number) => number;
    readonly render_cell: (a: number, b: number, c: number, d: number, e: number, f: number, g: number, h: number) => [number, number];
    readonly render_contract: (a: number, b: number, c: number, d: number, e: number, f: number, g: number, h: number, i: number, j: number) => [number, number];
    readonly render_diagram_edit: (a: number, b: number, c: number, d: number, e: number, f: number, g: number, h: number, i: number, j: number, k: number, l: number) => [number, number];
    readonly render_figure: (a: number, b: number, c: number, d: number, e: number, f: number) => [number, number];
    readonly render_mini_hist: (a: number, b: number, c: number, d: number, e: number, f: number, g: number, h: number, i: number) => [number, number];
    readonly render_mini_overlay: (a: number, b: number, c: number, d: number, e: number, f: number, g: number, h: number) => [number, number];
    readonly render_panel: (a: number, b: number, c: number, d: number, e: number, f: number, g: number, h: number, i: number, j: number) => [number, number];
    readonly render_stack: (a: number, b: number, c: number, d: number, e: number, f: number, g: number, h: number) => [number, number];
    readonly resolve_dashboard_theme: (a: number, b: number, c: number, d: number) => [number, number];
    readonly resolve_theme: (a: number, b: number) => [number, number];
    readonly roles_json: () => [number, number];
    readonly table_profile: (a: number, b: number) => [number, number];
    readonly threshold_rules: (a: number, b: number) => [number, number];
    readonly tooltip_fill: (a: number, b: number, c: number, d: number, e: number, f: number, g: number, h: number) => [number, number];
    readonly version: () => [number, number];
    readonly __wbindgen_malloc: (a: number, b: number) => number;
    readonly __wbindgen_realloc: (a: number, b: number, c: number, d: number) => number;
    readonly __wbindgen_exn_store: (a: number) => void;
    readonly __externref_table_alloc: () => number;
    readonly __wbindgen_externrefs: WebAssembly.Table;
    readonly __wbindgen_free: (a: number, b: number, c: number) => void;
    readonly __wbindgen_start: () => void;
}

export type SyncInitInput = BufferSource | WebAssembly.Module;

/**
 * Instantiates the given `module`, which can either be bytes or
 * a precompiled `WebAssembly.Module`.
 *
 * @param {{ module: SyncInitInput }} module - Passing `SyncInitInput` directly is deprecated.
 *
 * @returns {InitOutput}
 */
export function initSync(module: { module: SyncInitInput } | SyncInitInput): InitOutput;

/**
 * If `module_or_path` is {RequestInfo} or {URL}, makes a request and
 * for everything else, calls `WebAssembly.instantiate` directly.
 *
 * @param {{ module_or_path: InitInput | Promise<InitInput> }} module_or_path - Passing `InitInput` directly is deprecated.
 *
 * @returns {Promise<InitOutput>}
 */
export default function __wbg_init (module_or_path?: { module_or_path: InitInput | Promise<InitInput> } | InitInput | Promise<InitInput>): Promise<InitOutput>;
