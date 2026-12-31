// Benchmark for the per-frame pipeline (build tree -> layout -> paint
// -> diff -> plan_runs) at 80x24, the same work App performs per redraw
// (minus the actual terminal writes).
// Run: v -prod -o bench examples/bench && ./bench
//      (on proot machines add -cc clang -d use_bundled_libgc)
import term.ui as tui
import time
import vtui
import vtui.lowlevel as ll

fn main() {
	mut prev := ll.new_cell_buffer(80, 24)
	mut total_changes := 0
	iterations := 2000
	sw := time.new_stopwatch()
	for i in 0 .. iterations {
		ratio := f64(i % 100) / 100.0
		mut root := vtui.box(vtui.Layout{
			direction: .column
			padding:   1
			gap:       1
		}, tui.Color{ r: 63, g: 81, b: 181 }, [
			vtui.text_node('v-tui bench frame'),
			vtui.progress_bar(20, ratio),
			vtui.list_node_window(['a', 'b', 'c', 'd', 'e'], i % 5, 20, 3),
		])
		vtui.layout_root(mut root, 80, 24)
		mut b := ll.new_cell_buffer(80, 24)
		vtui.paint_node(mut b, root, tui.Color{})
		changes := ll.diff_cells(prev, b)
		total_changes += changes.len
		ll.plan_runs(changes)
		prev = b
	}
	elapsed_ms := sw.elapsed().milliseconds()
	ops_per_sec := f64(iterations) * 1000.0 / f64(elapsed_ms)
	println('iterations=${iterations} elapsed_ms=${elapsed_ms} frames_per_sec=${ops_per_sec:.1} avg_changes=${f64(total_changes) / f64(iterations):.1}')
}
