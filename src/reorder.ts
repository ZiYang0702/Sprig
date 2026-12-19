import type {Board, Task} from './model'

export type Move =
  | { kind: 'project'; projectId: string; slot: number }
  | { kind: 'task'; projectId: string; taskId: string; destinationId: string; slot: number }

export function displayOrder(tasks: Task[]) {
  return [...tasks.filter(t => t.pinned), ...tasks.filter(t => !t.pinned)]
}

// Slots count visible siblings, excluding the dragged item. Keep the original
// positions of hidden siblings so unpinning a task still restores its order.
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
  const peers = target.tasks.filter(t => !!t.pinned === !!task.pinned)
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
