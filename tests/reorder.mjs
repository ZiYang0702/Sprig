import assert from 'node:assert/strict'
import {displayOrder, reorder, toggleTask} from '../src/reorder.ts'

const task = (id, pinned=false) => ({id, title:id, note:'进度', done:false, pinned})
const marked = {...task('A'), starred:true, done:true, noteMarks:[{start:0,end:2,style:'bold'}]}
const board = {
  version:1, layout:'vertical',
  projects:[
    {id:'alpha', name:'甲', tasks:[marked, task('B',true), task('C'), task('D',true), task('E')]},
    {id:'beta', name:'乙', tasks:[task('F'), task('G',true)]},
    {id:'empty', name:'丙', tasks:[]}
  ]
}
const original = structuredClone(board)
const order = b => b.projects.map(p=>displayOrder(p.tasks).map(t=>t.id).join(''))
const move = (taskId,slot,destinationId='alpha') => reorder(board,{kind:'task',projectId:'alpha',taskId,destinationId,slot})
assert.deepEqual(order(board),['BDCEA','GF',''])
assert.equal(move('A',2),board)
assert.deepEqual(order(move('E',0)),['BDECA','GF',''])
assert.deepEqual(order(move('D',0)),['DBCEA','GF',''])
assert.deepEqual(order(move('A',0,'beta')),['BDCE','GFA',''])
assert.deepEqual(order(move('D',1,'beta')),['BCEA','GDF',''])
const transferred = move('A',0,'empty')
assert.deepEqual(order(transferred),['BDCE','GF','A'])
assert.deepEqual(transferred.projects[2].tasks[0],marked)
assert.equal(transferred.layout,'vertical')
assert.equal(move('C',0),board)
assert.equal(move('D',3),board)
assert.equal(move('A',0,'gone'),board)
assert.equal(move('missing',0),board)
assert.deepEqual(order(reorder(board,{kind:'project',projectId:'alpha',slot:2})),['GF','','BDCEA'])
assert.deepEqual(order(reorder(board,{kind:'project',projectId:'empty',slot:0})),['','BDCEA','GF'])
assert.deepEqual(board,original)

process.env.TZ = 'Pacific/Honolulu'
const localEvening = new Date('2026-12-22T05:00:00Z')
const localDay = '2026-12-21'
const history = [
  {...marked, id:'L', pinned:true},
  task('N', true),
  {...marked, id:'O', pinned:true, completedOn:'2026-12-20'},
  task('S'),
  task('T'),
  task('U')
]
const checkedS = toggleTask(history, 'S', 'done', localEvening)
assert.equal(checkedS.find(t => t.id === 'S').completedOn,localDay)
const checkedT = toggleTask(checkedS, 'T', 'done', localEvening)
const checkedN = toggleTask(checkedT, 'N', 'done', localEvening)
const columns = {
  ...board,
  projects:[
    {...board.projects[0], tasks:checkedN},
    {...board.projects[1], tasks:[task('F'), {...task('J'), done:true, completedOn:localDay}]}
  ]
}
assert.deepEqual(order(columns),['UNTSOL','FJ'])
const moveDated = (taskId, slot, destinationId='alpha') => reorder(columns, {
  kind:'task', projectId:'alpha', taskId, destinationId, slot
})
assert.deepEqual(order(moveDated('S',0)),['UNSTOL','FJ'])
assert.deepEqual(order(moveDated('N',0,'beta')),['UTSOL','FNJ'])
assert.equal(moveDated('N',1),columns)
const moved = moveDated('S',1,'beta')
const reloaded = JSON.parse(JSON.stringify(moved))
assert.deepEqual(order(reloaded),['UNTOL','FJS'])
assert.equal(reloaded.projects[1].tasks.find(t => t.id === 'S').completedOn,localDay)
assert.equal(Object.hasOwn(reloaded.projects[0].tasks.find(t => t.id === 'L'),'completedOn'),false)

const taskOrder = tasks => displayOrder(tasks).map(t => t.id).join('')
const unpinned = toggleTask(checkedN, 'N', 'pinned')
assert.equal(taskOrder(unpinned),'UNTSOL')
assert.equal(unpinned.find(t => t.id === 'N').completedOn,localDay)
const restoredT = toggleTask(checkedN, 'T', 'done', localEvening)
assert.equal(taskOrder(restoredT),'TUNSOL')
assert.equal(Object.hasOwn(restoredT.find(t => t.id === 'T'),'completedOn'),false)
const restoredN = toggleTask(checkedN, 'N', 'done', localEvening)
assert.equal(taskOrder(restoredN),'NUTSOL')
const restoredL = toggleTask(checkedN, 'L', 'done', localEvening)
assert.equal(taskOrder(restoredL),'LUNTSO')
assert.equal(restoredL.find(t => t.id === 'L').starred,true)
console.log('Task grouping, local completion dates, reordering and reload checks passed')
