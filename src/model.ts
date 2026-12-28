import {trimMarks, type Mark} from './marks'

export type Draft = {
  title: string
  note: string
  starred?: boolean
  pinned?: boolean
  followUpOn?: string
  titleMarks?: Mark[]
  noteMarks?: Mark[]
}
export type Task = Draft & { id: string; done: boolean; completedOn?: string }
export type Flag = 'starred' | 'pinned' | 'done'
export type Project = { id: string; name: string; tasks: Task[] }
export type Board = { version: 1; layout?: 'horizontal' | 'vertical'; timeZone?: string; projects: Project[] }
export type Snapshot = { board: Board; revision: string }
export type Settings = Snapshot & { pinned: boolean }
export type Editor =
  | { kind: 'project'; project?: Project }
  | { kind: 'task'; project: Project; task?: Task }
  | { kind: 'delete'; project: Project; task?: Task }

type Request = { action:'editing'; active:boolean } | ({ action: 'save' } & Snapshot) | { action:'pin'; pinned:boolean } |
  { action:'load' | 'ready' | 'hide' }

declare global {
  interface Window {
    sprigBeginUpdate(): boolean
    sprigEndUpdate(next: Snapshot | null): void
    webkit: { messageHandlers: { sprig: { postMessage(message:Request):Promise<unknown> } } }
  }
}
export function send(request: { action:'load' }): Promise<Settings>
export function send(request: { action:'save' } & Snapshot): Promise<string>
export function send(request: Request): Promise<unknown>
export function send(request: Request) {
  return window.webkit.messageHandlers.sprig.postMessage(request)
}

export function update(board: Board, editor: Editor, draft: Draft): Board {
  const title = draft.title.trim()
  const project = editor.project
  if (!project) {
    return { ...board, projects: [...board.projects, { id: crypto.randomUUID(), name: title, tasks: [] }] }
  }
  if (editor.kind === 'delete' && !editor.task)
    return { ...board, projects: board.projects.filter(p => p.id !== project.id) }

  const projects = board.projects.map(p => {
    if (p.id !== project.id) return p
    if (editor.kind === 'project') return { ...p, name: title }
    const task = editor.task
    if (editor.kind === 'delete') return { ...p, tasks: p.tasks.filter(t => t.id !== task?.id) }
    const content: Draft = {
      title, note: draft.note.trim(),
      ...(draft.starred != null && {starred:draft.starred}),
      ...(draft.pinned != null && {pinned:draft.pinned}),
      ...(!task?.done && draft.followUpOn && {followUpOn:draft.followUpOn}),
      ...(draft.titleMarks?.length && {titleMarks:trimMarks(draft.title, draft.titleMarks)}),
      ...(draft.noteMarks?.length && {noteMarks:trimMarks(draft.note, draft.noteMarks)})
    }
    const tasks = task
      ? p.tasks.map(t => t.id === task.id ? {
        id:t.id, done:t.done, ...(t.completedOn != null && {completedOn:t.completedOn}), ...content
      } : t)
      : [{id: crypto.randomUUID(), ...content, done: false}, ...p.tasks]
    return { ...p, tasks }
  })
  return { ...board, projects }
}
