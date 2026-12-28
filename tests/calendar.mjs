import assert from 'node:assert/strict'
import {dayKey, weekStart} from '../src/calendar.ts'
import {displayOrder, toggleTask, taskGroup} from '../src/reorder.ts'

const instant = new Date('2026-12-27T17:00:00Z')
const today = dayKey(instant, 'Asia/Shanghai')
assert.equal(today, '2026-12-28')
assert.equal(dayKey(instant, 'America/Puerto_Rico'), '2026-12-27')
assert.equal(weekStart('2027-01-03'), today)
assert.equal(weekStart('2027-01-04'), '2027-01-04')
assert.equal(weekStart('2024-03-03'), '2024-02-26')

const tasks = [
  {id:'done', done:true, completedOn:today},
  {id:'later', done:false, followUpOn:'2027-01-02'},
  {id:'soon', done:false, followUpOn:'2026-12-29'},
  {id:'due', done:false, followUpOn:today},
  {id:'star', done:false, pinned:true, followUpOn:'2026-12-29'},
  {id:'open', done:false}
]
const order = date => displayOrder(tasks, date).map(t => t.id)
assert.deepEqual(order(today), ['due','open','star','soon','later','done'])
assert.deepEqual(order('2026-12-29'), ['star','soon','due','open','later','done'])
assert.equal(taskGroup(tasks[3], today), taskGroup(tasks[5], today))
const checked = toggleTask(tasks, 'later', 'done', instant, 'Asia/Shanghai')
assert.equal(checked[0].completedOn, today)
assert.equal(checked[0].followUpOn, undefined)
const reopened = toggleTask(checked, 'later', 'done')
assert.equal(reopened[0].completedOn, undefined)
assert.equal(reopened[0].followUpOn, undefined)
assert.equal(tasks[1].followUpOn, '2027-01-02')
console.log('Calendar, time zone and follow-up checks passed')
