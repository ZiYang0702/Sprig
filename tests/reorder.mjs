import assert from 'node:assert/strict'
import {displayOrder, reorder} from '../src/reorder.ts'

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
assert.deepEqual(order(board),['BDACE','GF',''])
assert.deepEqual(order(move('A',2)),['BDCEA','GF',''])
assert.deepEqual(order(move('E',0)),['BDEAC','GF',''])
assert.deepEqual(order(move('D',0)),['DBACE','GF',''])
assert.deepEqual(order(move('A',0,'beta')),['BDCE','GAF',''])
assert.deepEqual(order(move('D',1,'beta')),['BACE','GDF',''])
const transferred = move('A',0,'empty')
assert.deepEqual(order(transferred),['BDCE','GF','A'])
assert.deepEqual(transferred.projects[2].tasks[0],marked)
assert.equal(transferred.layout,'vertical')
assert.equal(move('C',1),board)
assert.equal(move('D',3),board)
assert.equal(move('A',0,'gone'),board)
assert.equal(move('missing',0),board)
assert.deepEqual(order(reorder(board,{kind:'project',projectId:'alpha',slot:2})),['GF','','BDACE'])
assert.deepEqual(order(reorder(board,{kind:'project',projectId:'empty',slot:0})),['','BDACE','GF'])
assert.deepEqual(board,original)
console.log('Project, task and pinned ordering checks passed')
