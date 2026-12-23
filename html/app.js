// The heist panel: what to do now, the time left, what is in the bag and whether the alarm went off.
const root = document.getElementById('panel')

function h(tag, cls, ...kids) {
  const el = document.createElement(tag)
  if (cls) el.className = cls
  el.append(...kids)
  return el
}
const row = (label, value) => h('div', 'mrow', h('span', '', label), h('b', '', value))

function bar(label, percent) {
  const fill = h('i', '')
  fill.style.width = Math.max(0, Math.min(100, percent)) + '%'
  return h('div', 'bar', row(label, percent + '%'), h('div', 'track', fill))
}

function draw(d) {
  const parts = [h('h1', '', d.title), h('div', d.warn ? 'status warn' : 'status', (d.warn ? '! ' : '') + d.status)]
  for (const [label, percent] of d.bars || []) parts.push(bar(label, percent))
  for (const [label, value] of d.rows || []) parts.push(row(label, value))
  for (const [key, text] of d.hints || []) parts.push(h('div', 'hint', h('kbd', '', key), h('span', '', text)))
  root.className = ['right', 'left', 'top-left', 'top'].includes(d.position) ? d.position : 'right'
  root.replaceChildren(...parts)
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'hide') root.hidden = true
  if (data.action === 'panel') { draw(data); root.hidden = false }
})
