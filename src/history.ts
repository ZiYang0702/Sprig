import type {Task} from './model'

// Keep displayOrder's date, pin and manual ordering within each day.
export function splitHistory(ordered: Task[], today: string) {
  const pending: Task[] = []
  const days = new Map<string, Task[]>()
  for (const task of ordered) {
    if (!task.done) {
      pending.push(task)
      continue
    }
    const date = task.completedOn ?? ''
    const group = days.get(date)
    if (group) group.push(task)
    else days.set(date, [task])
  }
  const history = Array.from(days, ([date, tasks]) => ({date, tasks, isToday:date === today}))
  return {pending, history}
}
