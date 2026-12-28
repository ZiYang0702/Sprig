import * as stylex from '@stylexjs/stylex'
import {CalendarClock, Check, ChevronDown, ChevronRight, Pin, Plus, Star} from 'lucide-react'
import {memo, useRef, useState, useLayoutEffect, type ReactNode} from 'react'
import {dayKey} from './calendar'
import {splitHistory} from './history'
import {displayOrder, taskGroup} from './reorder'
import type {Editor, Flag, Project, Task} from './model'
import {Formatted} from './Formatted'
import {s} from './styles'

type Props = {
  vertical: boolean
  today?: string
  project: Project
  edit: (editor: Editor) => void
  toggle: (project: Project, task: Task, flag: Flag) => void
  rename: (project: Project, name: string) => void
}

function ProjectName({project, rename}: Pick<Props, 'project' | 'rename'>) {
  const [editing, setEditing] = useState(false)
  const input = useRef<HTMLInputElement>(null)
  useLayoutEffect(() => {
    if (editing) input.current?.select()
  }, [editing])

  return <h2 {...stylex.props(s.projectName)}>
    {editing ? <input ref={input} {...stylex.props(s.rename)} autoFocus autoComplete="off"
      aria-label="项目名称" defaultValue={project.name} onBlur={ev => {
        const name = ev.currentTarget.value.trim()
        setEditing(false)
        if (name && name !== project.name) rename(project, name)
      }} onKeyDown={ev => {
        if (ev.nativeEvent.isComposing || ev.nativeEvent.keyCode === 229) return
        if (ev.key === 'Escape') {
          ev.stopPropagation()
          ev.currentTarget.value = project.name
          ev.currentTarget.blur()
        } else if (ev.key === 'Enter') ev.currentTarget.blur()
      }}/> :
      <button data-drag="project" {...stylex.props(s.nameButton)} aria-label={'重命名项目 '+project.name}
        title={project.name+' · 拖动排序，双击重命名'} onDoubleClick={() => setEditing(true)}
        onClick={ev => { if (ev.detail === 0) setEditing(true) }}>{project.name}</button>}
  </h2>
}

function monthDay(date: string) {
  return Number(date.slice(5, 7))+'/'+Number(date.slice(8, 10))
}

function TaskRow({project, task, edit, toggle, today}: Pick<Props, 'project' | 'edit' | 'toggle'> & {task: Task; today: string}) {
  const star = task.starred ? '取消星标' : '加星标'
  const pin = task.pinned ? '取消置顶' : '置顶'
  const completedOn = task.done ? task.completedOn : undefined
  const followUpOn = !task.done && task.followUpOn && task.followUpOn > today ? task.followUpOn : undefined
  const dated = !!(completedOn || followUpOn)
  return <article data-task={task.id} data-waiting={followUpOn ? '' : undefined} data-task-group={taskGroup(task, today)}
    data-history-date={task.done ? completedOn ?? '' : undefined} {...stylex.props(s.task)}>
    <button {...stylex.props(s.check)} role="checkbox" aria-checked={task.done}
      aria-label={(task.done ? '恢复 ' : '完成 ')+task.title} onClick={() => toggle(project, task, 'done')}>
      <span {...stylex.props(s.circle, task.done && s.checked)}>
        {task.done && <Check size={12} strokeWidth={3.2}/>}
      </span>
    </button>
    <button data-drag="task" {...stylex.props(s.content)} aria-label={'编辑 '+task.title}
      onClick={() => edit({kind:'task', project, task})}>
      <span {...stylex.props(s.taskTitle, dated && s.datedTitle)}><Formatted text={task.title} marks={task.titleMarks}/></span>
      {task.note && <span {...stylex.props(s.note)}><Formatted text={task.note} marks={task.noteMarks}/></span>}
    </button>
    <div {...stylex.props(s.quick, dated && s.datedQuick)}>
      <button {...stylex.props(s.mini, task.starred && s.star)} aria-pressed={!!task.starred}
        aria-label={star+' '+task.title} title={star} onClick={() => toggle(project, task, 'starred')}>
        <Star size={15} fill={task.starred ? 'currentColor' : 'none'}/>
      </button>
      <button {...stylex.props(s.mini, task.pinned && s.active)} aria-pressed={!!task.pinned}
        aria-label={pin+' '+task.title} title={pin} onClick={() => toggle(project, task, 'pinned')}>
        <Pin size={14} fill={task.pinned ? 'currentColor' : 'none'}/>
      </button>
    </div>
    {followUpOn && <span data-follow-up-on={followUpOn} title={'跟进日期 '+followUpOn} {...stylex.props(s.numbers, s.completionDate)}>
      {monthDay(followUpOn)}
    </span>}
    {completedOn && <time dateTime={completedOn} title={completedOn} {...stylex.props(s.numbers, s.completionDate)}>
      {monthDay(completedOn)}
    </time>}
  </article>
}

function HistoryDay({date, tasks, isToday, today, name, row}: {
  date: string; tasks: Task[]; isToday: boolean; today: string; name: string; row: (task: Task) => ReactNode
}) {
  const [expanded, setExpanded] = useState(isToday)
  const label = isToday ? '今天 · '+date : date || '未记录日期'
  const year = date.slice(0, 4)
  const shortLabel = !date ? label : isToday ? '今天' :
    (year === today.slice(0, 4) ? '' : year+'/') + monthDay(date)
  const Chevron = expanded ? ChevronDown : ChevronRight
  return <>
    <button {...stylex.props(s.numbers, s.history)} data-history-date={date} data-task-group={taskGroup(tasks[0], today)}
      title={date || label} aria-expanded={expanded} aria-label={name+' 的已完成 · '+label} onClick={() => setExpanded(!expanded)}>
      <Chevron size={14} aria-hidden="true"/>{shortLabel}<span {...stylex.props(s.historyCount)}>{tasks.length}</span>
    </button>
    {expanded && tasks.map(row)}
  </>
}

export const Column = memo(function Column({project, edit, toggle, rename, vertical, today = dayKey(new Date())}: Props) {
  const {name, tasks} = project
  const ordered = displayOrder(tasks, today)
  const {pending, history} = splitHistory(ordered, today)
  const firstWaiting = pending.findIndex(task => task.followUpOn && task.followUpOn > today)
  const current = firstWaiting < 0 ? pending : pending.slice(0, firstWaiting)
  const waiting = firstWaiting < 0 ? [] : pending.slice(firstWaiting)
  const done = tasks.length - pending.length
  const row = (task: Task) => <TaskRow key={task.id} project={project} task={task} edit={edit} toggle={toggle} today={today}/>
  const list = useRef<HTMLDivElement>(null)
  const previous = useRef(tasks)
  useLayoutEffect(() => {
    const old = new Map(previous.current.map(t => [t.id, t]))
    const revealed = ordered.find(t => {
      const prior = old.get(t.id)
      return !prior || (t.pinned && !prior.pinned) || (!t.done && (prior.done || prior.followUpOn !== t.followUpOn))
    })
    if (revealed && list.current) {
      let item = list.current.querySelector(`[data-task="${CSS.escape(revealed.id)}"]`)
      if (!item && revealed.done) {
        item = list.current.querySelector(`button[data-history-date="${CSS.escape(revealed.completedOn ?? '')}"]`)
      }
      item?.scrollIntoView({block:'nearest', inline:'nearest'})
    }
    previous.current = tasks
  }, [tasks])

  return <section data-project={project.id} {...stylex.props(s.column,vertical && s.stackedColumn)} aria-label={name}>
    <div data-project-head {...stylex.props(s.head,vertical && s.stackedHead)}>
      <ProjectName project={project} rename={rename}/>
      <button {...stylex.props(s.add)} aria-label={'添加待办到 '+name} title="添加待办"
        onClick={() => edit({kind:'task', project})}><Plus size={18}/></button>
      <button {...stylex.props(s.numbers, s.count)} title="编辑项目" aria-label={'编辑项目 '+name}
        onClick={() => edit({kind:'project', project})}>
        <svg width="14" height="14" viewBox="0 0 16 16" aria-hidden="true" fill="none" strokeWidth="2">
          <circle cx="8" cy="8" r="6" stroke="currentColor" opacity=".2"/>
          {done > 0 && <circle cx="8" cy="8" r="6" transform="rotate(-90 8 8)" pathLength="1"
            stroke="var(--accent)" strokeLinecap="round" strokeDasharray={done/tasks.length+' 1'}/>}
        </svg>
        {done}/{tasks.length}
      </button>
    </div>
    <div data-task-list ref={list} {...stylex.props(s.list,vertical && s.stackedList)} aria-label={name+' 的待办'}>
      {current.map(row)}
      {waiting.length > 0 && <div role="group" aria-label={name+' 的等待跟进'}>
        <div data-waiting data-task-group={taskGroup(waiting[0], today)} {...stylex.props(s.numbers, s.row, s.waiting)}>
          <CalendarClock size={14} aria-hidden="true"/>等待跟进<span {...stylex.props(s.historyCount)}>{waiting.length}</span>
        </div>
        {waiting.map(row)}
      </div>}
      {history.map(day => <HistoryDay key={today+'/'+day.date} {...day} today={today} name={name} row={row}/>)}
    </div>
  </section>
})
