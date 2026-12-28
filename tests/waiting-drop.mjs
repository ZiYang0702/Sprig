import assert from 'node:assert/strict'
import {taskDropSlot} from '../src/drag.ts'
import {taskGroup} from '../src/reorder.ts'

const today = '2026-12-28'
function row(followUpOn, top = 0, header = false) {
  return {
    dataset:{
      task:header ? undefined : 'task',
      taskGroup:taskGroup({done:false, followUpOn}, today),
      waiting:followUpOn > today ? '' : undefined
    },
    getAttribute:() => null,
    getBoundingClientRect:() => ({top, height:30, bottom:top+30})
  }
}
const later = '2026-12-30'
const waiting = [row(later, 10, true), row(later, 40)]
const point = {x:0, y:100}
assert.deepEqual(taskDropSlot(row(), waiting, point), {slot:0, y:10})
assert.deepEqual(taskDropSlot(row(today), waiting, point), {slot:0, y:10})
assert.deepEqual(taskDropSlot(row('2026-12-29'), waiting, point), {slot:0, y:40})
assert.deepEqual(taskDropSlot(row(later), waiting, point), {slot:1, y:70})
console.log('Waiting drop slots: 4 checks passed.')
