import type {Board, Flag, Task} from './model'

export type Move =
  | { kind: 'project'; projectId: string; slot: number }
  | { kind: 'task'; projectId: string; taskId: string; destinationId: string; slot: number }

export function taskGroup(task: Task) {
  const active = Number(!task.done)
  const date = task.done ? task.completedOn ?? '' : ''
  const pinned = Number(!!task.pinned)
  return `${active}/${date}/${pinned}`
}

export function compareTaskGroups(left: string, right: string) {
  return left === right ? 0 : left > right ? -1 : 1
}

export function displayOrder(tasks: Task[]) {
  return [...tasks].sort((left, right) => compareTaskGroups(taskGroup(left), taskGroup(right)))
}

export function toggleTask(tasks: Task[], taskId: string, flag: Flag, now = new Date()) {
  const task = tasks.find(t => t.id === taskId)
  if (!task) return tasks
  if (flag !== 'done') return tasks.map(t => t === task ? {...t, [flag]: !t[flag]} : t)

  const next = {...task, done: !task.done}
  if (next.done) {
    const year = String(now.getFullYear()).padStart(4, '0')
    const month = String(now.getMonth() + 1).padStart(2, '0')
    const day = String(now.getDate()).padStart(2, '0')
    next.completedOn = `${year}-${month}-${day}`
  } else {
    delete next.completedOn
  }
  return [next, ...tasks.filter(t => t !== task)]
}

export function reorder(board: Board, move: Move): Board {
  const {projects} = board
  const source = projects.find(p => p.id === move.projectId)
  if (!source || !Number.isInteger(move.slot) || move.slot < 0) return board

  if (move.kind === 'project') {
    if (move.slot >= projects.length || projects[move.slot] === source) return board
    const ordered = projects.filter(p => p !== source)
    ordered.splice(move.slot, 0, source)
    return {...board, projects:ordered}
  }

  const target = projects.find(p => p.id === move.destinationId)
  const task = source.tasks.find(t => t.id === move.taskId)
  if (!target || !task) return board
  const group = taskGroup(task)
  const peers = target.tasks.filter(t => taskGroup(t) === group)
  if (source === target && peers[move.slot] === task) return board
  const others = peers.filter(t => t !== task)
  if (move.slot > others.length) return board
  const tasks = target.tasks.filter(t => t !== task)
  const before = others[move.slot]
  tasks.splice(before ? tasks.indexOf(before) : tasks.length, 0, task)
  return {...board, projects:projects.map(p => {
    if (p === target) return {...p, tasks}
    if (p === source) return {...p, tasks:p.tasks.filter(t => t !== task)}
    return p
  })}
}
