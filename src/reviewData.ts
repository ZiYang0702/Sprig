import {weekStart} from './calendar.ts'
import type {Project, Task} from './model'
import {displayOrder} from './reorder.ts'

export type Period = '今日' | '本周'

export function reviewData(projects: Project[], today: string, period: Period) {
  const first = period === '今日' ? today : weekStart(today)
  const dates = period === '今日' ? today : first + ' 至 ' + today
  const groups = projects.map(project => {
    const done: Task[] = [], open: Task[] = [], waiting: Task[] = []
    for (const task of displayOrder(project.tasks, today)) {
      if (task.done) {
        if (task.completedOn && task.completedOn >= first && task.completedOn <= today) done.push(task)
      } else if (task.followUpOn && task.followUpOn > today) waiting.push(task)
      else open.push(task)
    }
    const sections = [
      {label:period + '完成', tasks:done},
      {label:'当前待办', tasks:open},
      {label:'等待跟进', tasks:waiting}
    ].filter(section => section.tasks.length)
    return {id:project.id, name:project.name, sections}
  }).filter(project => project.sections.length)
  return {period, dates, groups}
}

export function reviewText({period, dates, groups}: ReturnType<typeof reviewData>) {
  return [period + '回顾 · ' + dates, ...groups.map(project => [
    project.name,
    ...project.sections.map(({label, tasks}) => label + '：' + tasks.map(t => t.title.trim().replace(/\s+/g, ' ')).join('、'))
  ].join('\n'))].join('\n\n')
}
