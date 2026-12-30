// v-tui counter example with the App facade: Signal[int] + Tracker.
// +/- or Up/Down changes the value; q/Esc quits (App default).
// Run: v -o counter examples/counter && ./examples/counter/counter
// (on proot machines add -cc clang -d use_bundled_libgc)
import term.ui as tui
import vtui

struct CounterState {
mut:
	count   vtui.Signal[int]
	tracker vtui.Tracker
}

const indigo = tui.Color{ r: 63, g: 81, b: 181 }
const dark = tui.Color{ r: 24, g: 24, b: 30 }

fn build_scene(st &CounterState) vtui.Node {
	return vtui.box(vtui.Layout{
		direction: .column
		align:     .stretch
	}, dark, [
		vtui.box(vtui.Layout{
			direction: .row
			height:    9
			margin:    2
			padding:   1
			align:     .center
		}, indigo, [
			vtui.container_node(vtui.Layout{ direction: .column }, [
				vtui.text_node('Counter (Signal + Tracker)'),
				vtui.text_node('count = ${st.count.get()}'),
				vtui.text_node('+/- or Up/Down to change'),
				vtui.text_node('q or Esc to quit'),
			]),
		]),
	])
}

fn counter_key(mut st &CounterState, e &tui.Event) bool {
	if e.code == .up || e.code == .plus {
		st.count.set(st.count.get() + 1)
	} else if e.code == .down || e.code == .minus {
		st.count.set(st.count.get() - 1)
	}
	// false: redraw purely from dirty_check; q/Esc use the App default.
	return false
}

fn main() {
	mut st := &CounterState{
		count:   vtui.signal(0)
		tracker: vtui.new_tracker()
	}
	mut app := vtui.new_app(fn [st] () vtui.Node { return build_scene(st) })
	app.on_key = fn [mut st] (e &tui.Event) bool { return counter_key(mut st, e) }
	app.dirty_check = fn [st] () bool { return vtui.watch(mut st.tracker, 'count', &st.count) }
	app.title = 'v-tui counter'
	app.run()!
}
