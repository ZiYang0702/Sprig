import type {PointerEvent as ReactPointerEvent} from 'react'
import {compareTaskGroups, type Move} from './reorder.ts'

type Point = {x: number; y: number}

function edgeStep(position: number, start: number, end: number) {
  const pad = Math.min(42, (end - start) / 4)
  const delta = Math.max(0, position - end + pad) - Math.max(0, start + pad - position)
  return Math.sign(delta) * Math.min(14, Math.ceil(Math.abs(delta) / 3))
}

function autoScroll(element: HTMLElement, point: Point, horizontal: boolean) {
  const rect = element.getBoundingClientRect()
  const key = horizontal ? 'scrollLeft' : 'scrollTop'
  const previous = element[key]
  const amount = horizontal ? edgeStep(point.x, rect.left, rect.right) : edgeStep(point.y, rect.top, rect.bottom)
  if (amount) element[key] += amount
  return previous !== element[key]
}

function slotAt(siblings: HTMLElement[], point: Point, horizontal: boolean) {
  const index = siblings.findIndex(node => {
    const rect = node.getBoundingClientRect()
    return horizontal ? point.x < rect.left + rect.width / 2 : point.y < rect.top + rect.height / 2
  })
  return index < 0 ? siblings.length : index
}

function overlay(className: string) {
  const element = document.createElement('div')
  element.className = className
  element.setAttribute('aria-hidden', 'true')
  document.body.append(element)
  return element
}

export function taskDropSlot(source: HTMLElement, rows: HTMLElement[], point: Point) {
  const group = source.dataset.taskGroup!
  // A collapsed day hides both pin groups. Visible rows alone cannot tell us an insertion slot.
  const date = source.dataset.historyDate
  const header = source.dataset.waiting !== undefined
    ? rows.find(row => !row.dataset.task && row.dataset.waiting !== undefined)
    : date === undefined ? undefined : rows.find(row => !row.dataset.task && row.dataset.historyDate === date)
  if (header?.getAttribute('aria-expanded') === 'false') return
  const peers = rows.filter(row => row.dataset.task && row.dataset.taskGroup === group)
  const slot = slotAt(peers, point, false)
  const nextGroup = rows.find(row => row !== header && compareTaskGroups(group, row.dataset.taskGroup!) < 0)
  const y = (peers[slot] ?? nextGroup)?.getBoundingClientRect().top ??
    (peers[slot - 1] ?? rows.at(-1))?.getBoundingClientRect().bottom
  return {slot, y}
}

function placement(board: HTMLElement, source: HTMLElement, point: Point, line: HTMLElement, scrolling: boolean) {
  const horizontal = board.dataset.layout === 'horizontal'
  const bounds = board.getBoundingClientRect()
  if (point.x < bounds.left || point.x > bounds.right || point.y < bounds.top || point.y > bounds.bottom) {
    line.hidden = true
    return {}
  }
  let moved = scrolling && autoScroll(board, point, horizontal)
  const columns = Array.from(board.querySelectorAll<HTMLElement>('section[data-project]'))
  const projectId = source.closest<HTMLElement>('section')!.dataset.project!
  line.hidden = false

  if (!source.dataset.task) {
    const peers = columns.filter(el => el !== source)
    const slot = slotAt(peers, point, horizontal)
    const anchor = peers[slot] ?? peers[slot - 1]
    const rect = anchor.getBoundingClientRect()
    const after = slot === peers.length
    const x = horizontal ? (after ? rect.right + 6 : rect.left - 8) : rect.left
    const y = horizontal ? rect.top : (after ? rect.bottom + 6 : rect.top - 8)
    drawLine(line, x, y, horizontal ? 3 : rect.width, horizontal ? rect.height : 3)
    return {move:{kind:'project', projectId, slot} as const, moved}
  }

  const target = columns.find(col => {
    const rect = col.getBoundingClientRect()
    return horizontal ? point.x < rect.right + 7 : point.y < rect.bottom + 7
  }) ?? columns[columns.length - 1]
  const list = target.querySelector<HTMLElement>('[data-task-list]')!
  if (scrolling && horizontal) moved = autoScroll(list, point, false) || moved
  const rows = Array.from(list.querySelectorAll<HTMLElement>('[data-task-group]')).filter(row => row !== source)
  const drop = taskDropSlot(source, rows, point)
  if (!drop) {
    line.hidden = true
    return {moved}
  }
  const rect = list.getBoundingClientRect()
  const y = drop.y ?? rect.top
  const top = horizontal ? Math.max(bounds.top + 2, rect.top) :
    target.querySelector<HTMLElement>('[data-project-head]')!.getBoundingClientRect().bottom
  const bottom = Math.min(bounds.bottom - 2, rect.bottom)
  const x = Math.max(bounds.left + 6, rect.left + 13)
  const end = Math.min(bounds.right - 6, rect.right - 13)
  line.hidden = bottom < top || end <= x
  drawLine(line, x, Math.max(top, Math.min(bottom, y)) - 1, end - x, 3)
  return {
    move:{kind:'task', projectId, taskId:source.dataset.task, destinationId:target.dataset.project!, slot:drop.slot} as const,
    target, moved
  }
}

function drawLine(line: HTMLElement, x: number, y: number, width: number, height: number) {
  line.style.transform = `translate3d(${x}px,${y}px,0)`
  line.style.width = width + 'px'
  line.style.height = height + 'px'
}

export function beginDrag(event: ReactPointerEvent<HTMLElement>, commit: (move: Move) => void) {
  if (!event.isPrimary || event.button !== 0 || event.ctrlKey) return
  const hit = event.target as HTMLElement
  if (hit.closest('input,textarea,button:not([data-drag])')) return
  const board = event.currentTarget
  const source = hit.closest<HTMLElement>('article') ??
    hit.closest('[data-project-head]')?.closest<HTMLElement>('section')
  if (!source || (!source.dataset.task && board.children.length === 1)) return

  const {pointerId, clientX, clientY} = event
  const point = {x:clientX, y:clientY}
  const listeners = new AbortController()
  const options = {signal:listeners.signal, capture:true}
  let preview: HTMLElement | undefined
  let line: HTMLElement | undefined
  let target: HTMLElement | undefined
  let animation = 0

  function render() {
    animation = 0
    if (!line || !preview || !source) return
    const x = Math.min(point.x + 12, innerWidth - preview.offsetWidth - 8)
    const y = Math.min(point.y + 14, innerHeight - preview.offsetHeight - 8)
    preview.style.transform = `translate3d(${x}px,${y}px,0)`
    const result = placement(board, source, point, line, true)
    if (result.target !== target) {
      target?.removeAttribute('data-drop')
      target = result.target
      target?.setAttribute('data-drop','')
    }
    if (result.moved) animation = requestAnimationFrame(render)
  }

  function cancel() {
    listeners.abort()
    cancelAnimationFrame(animation)
    if (!preview) return
    preview.remove()
    line?.remove()
    target?.removeAttribute('data-drop')
    source?.removeAttribute('data-lifted')
    board.removeAttribute('data-sorting')
    if (board.hasPointerCapture(pointerId)) board.releasePointerCapture(pointerId)
    // WebKit can send a final click to the original button after pointerup.
    const block = (click: MouseEvent) => { click.preventDefault(); click.stopImmediatePropagation() }
    window.addEventListener('click', block, {capture:true, once:true})
    setTimeout(() => window.removeEventListener('click', block, true), 0)
  }

  window.addEventListener('pointermove', e => {
    if (e.pointerId !== pointerId) return
    point.x = e.clientX
    point.y = e.clientY
    if (!preview) {
      if (Math.hypot(point.x-clientX, point.y-clientY) < 5) return
      board.setPointerCapture(pointerId)
      board.setAttribute('data-sorting','')
      source.setAttribute('data-lifted','')
      preview = overlay('sort-preview')
      preview.textContent = source.dataset.task ? source.querySelector('[data-drag=task] span')?.textContent ?? '' : source.getAttribute('aria-label')
      line = overlay('sort-line')
    }
    e.preventDefault()
    if (!animation) animation = requestAnimationFrame(render)
  }, options)
  window.addEventListener('pointerup', e => {
    if (e.pointerId !== pointerId) return
    const move = line && placement(board, source, {x:e.clientX,y:e.clientY}, line, false).move
    cancel()
    if (move) commit(move)
  }, options)
  window.addEventListener('keydown', e => {
    if (e.key === 'Escape') {
      e.preventDefault()
      e.stopImmediatePropagation()
      cancel()
    }
  }, options)
  window.addEventListener('pointercancel', cancel, options)
  window.addEventListener('blur', cancel, {signal:listeners.signal})
  window.addEventListener('pagehide', cancel, options)
  board.addEventListener('lostpointercapture', cancel, options)
}
