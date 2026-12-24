import QtQuick
import QtTest
import "../../../modules/bar/widgets/workspacesWidgetLogic.js" as Logic

TestCase {
    name: "WorkspacesWidgetLogic"

    function test_span() {
        const lengths = [40, 15, 20, 15];
        compare(Logic.span(lengths, 4, 0), { lo: 0, hi: 40 });
        compare(Logic.span(lengths, 4, 2), { lo: 63, hi: 83 });
        compare(Logic.span(lengths, 4, 4), null);
        compare(Logic.span(lengths, 4, -1), null);
        compare(Logic.span(undefined, 4, 0), null);
    }

    function test_durations() {
        // Moving forward: the far end leads.
        compare(Logic.durations({ lo: 0, hi: 40 }, { lo: 63, hi: 103 }, 450), { lo: 450, hi: 270 });
        // Moving back: the near end leads.
        compare(Logic.durations({ lo: 63, hi: 103 }, { lo: 0, hi: 40 }, 450), { lo: 270, hi: 450 });
        compare(Logic.durations(null, { lo: 0, hi: 40 }, 450), { lo: 450, hi: 450 });
        compare(Logic.durations({ lo: 0, hi: 20 }, { lo: 0, hi: 40 }, 450), { lo: 450, hi: 450 });
        compare(Logic.durations({ lo: 0, hi: 20 }, { lo: 30, hi: 40 }, 0), { lo: 0, hi: 0 });
    }
}
