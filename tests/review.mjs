import assert from 'node:assert/strict'
import {reviewData, reviewText} from '../src/reviewData.ts'
import {dayKey} from '../src/calendar.ts'

const task = (title, completedOn) => ({id:title, title, note:'内部备注', done:true, completedOn})
const open = (title, followUpOn) => ({...task(title), done:false, followUpOn})
const projects = [
  {id:'1', name:'归档', tasks:[task('老数据'), task('上周','2026-12-27')]},
  {id:'2', name:'产品', tasks:[
    task('下周','2027-01-04'), task('周一','2026-12-28'), task('发布','2027-01-03'),
    open('跟进','2027-01-04'), open('到期','2027-01-03'), open('审核\n设计','2026-12-31')
  ]},
  {id:'3', name:'运营', tasks:[open('宣传')]}
]
const snapshot = structuredClone(projects)
const instant = new Date('2027-01-02T17:00:00Z')
const today = dayKey(instant, 'Asia/Shanghai')
const daily = reviewText(reviewData(projects, today, '今日'))
assert.equal(daily, `今日回顾 · 2027-01-03

产品
今日完成：发布
当前待办：到期、审核 设计
等待跟进：跟进

运营
当前待办：宣传`)
assert.equal(reviewText(reviewData(projects, today, '本周')), daily
  .replace('今日回顾 · ', '本周回顾 · 2026-12-28 至 ')
  .replace('今日完成：发布', '本周完成：发布、周一'))
const previous = reviewText(reviewData(projects, dayKey(instant, 'America/New_York'), '本周'))
assert.match(previous, /本周完成：周一\n当前待办：审核 设计\n等待跟进：到期、跟进/)
assert.deepEqual(projects, snapshot)
assert.deepEqual(reviewData([projects[0]], today, '本周').groups, [])
const long = [{id:'4', name:'编辑', tasks:[open('🌱'.repeat(50))]}]
assert.ok(reviewText(reviewData(long, today, '今日')).endsWith('🌱'.repeat(50)))
console.log('Review dates, project grouping, waiting tasks and plain text checks passed')
