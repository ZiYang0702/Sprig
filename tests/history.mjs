import assert from 'node:assert/strict'
import {taskDropSlot} from '../src/drag.ts'
import {splitHistory} from '../src/history.ts'
import {displayOrder, taskGroup} from '../src/reorder.ts'

const today = '2026-12-28'
const yesterday = '2026-12-27'
const finished = (id, completedOn, pinned = false) => ({id, title:id, done:true, completedOn, pinned})
const pending = {id:'todo', title:'todo', done:false}
const old = finished('old', yesterday)
const pinned = finished('pin', yesterday, true)
const legacy = finished('legacy')
const tasks = [legacy, old, finished('today', today), pending, pinned, finished('next', yesterday)]
const ordered = displayOrder(tasks, today)
const result = splitHistory(ordered, today)
assert.deepEqual(result.pending, [pending])
assert.deepEqual(result.history.map(day => [day.date, day.isToday, day.tasks.map(t => t.id)]), [
  [today, true, ['today']],
  [yesterday, false, ['pin', 'old', 'next']],
  ['', false, ['legacy']]
])
assert.equal(splitHistory(ordered, '2026-12-29').history.some(day => day.isToday), false)
assert.deepEqual(splitHistory([], today), {pending:[], history:[]})

// A day header participates in line placement but is never a task slot.
const row = (task, top = 0, expanded) => ({
  dataset:{
    task:expanded === undefined ? task.id : undefined,
    taskGroup:taskGroup(task, today),
    historyDate:task.done ? task.completedOn ?? '' : undefined
  },
  getAttribute:key => key === 'aria-expanded' ? String(expanded) : null,
  getBoundingClientRect:() => ({top, height:30, bottom:top+30})
})
const point = {x:0, y:100}
const folded = [row(pinned, 30, false), row(legacy, 60, false)]
for (const task of [pinned, old, legacy]) {
  assert.equal(taskDropSlot(row(task), folded, point), undefined)
}
assert.deepEqual(taskDropSlot(row(pending), folded, point), {slot:0, y:30})
const expanded = [row(old, 30, true), row(old, 60), row(legacy, 90, false)]
assert.deepEqual(taskDropSlot(row(pinned), expanded, point), {slot:0, y:60})
assert.deepEqual(taskDropSlot(row(old), expanded, point), {slot:1, y:90})
assert.deepEqual(taskDropSlot(row(old), [], point), {slot:0, y:undefined})
console.log('Completion history, date rollover, collapsed and expanded drop slots passed')
