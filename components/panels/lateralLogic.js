.pragma library

// Geometry of LateralPanel. Pure, so it can be unit tested.

const MAIN_WIDTH = 720;
const MAIN_HEIGHT = 640;
// Room for the bar dashboards (380 px of content) shown as subpanels (P4-016).
const SUBPANEL_WIDTH = 412;

// area: { x, y, width, height } inside the bars, already inset by the margin.
// Sizes depend only on the area, never on the content. The main panel is at
// the right and vertically centred; subpanel i is at its left. When they do
// not all fit, a newer subpanel covers the older one, and on a very narrow
// monitor the main panel.
// Returns { main, subpanels } with one rectangle per subpanel.
function layout(area, gap, count) {
    const width = Math.max(0, Math.min(MAIN_WIDTH, area.width));
    const height = Math.max(0, Math.min(MAIN_HEIGHT, area.height));
    const main = {
        x: area.x + area.width - width,
        y: area.y + Math.round((area.height - height) / 2),
        width: width,
        height: height
    };
    const sub = Math.min(SUBPANEL_WIDTH, width);
    const slots = Math.floor((main.x - area.x) / (sub + gap));
    const subpanels = [];
    for (let i = 0; i < count; i++) {
        const slot = Math.min(i, slots - 1);
        const x = slots > 0 ? main.x - (slot + 1) * (sub + gap) : main.x;
        subpanels.push({ x: x, y: main.y, width: sub, height: height });
    }
    return { main: main, subpanels: subpanels };
}
