// Local, deterministic simulation. Only the recording player loads media.
const el = id => document.getElementById(id)
let zh = new URLSearchParams(location.search).get('lang') === 'zh'
const t = (en, cn) => zh ? cn : en
let stage = 'ready', selected = 0, list = false, clip = 0
let pending = []
function advance(next, focus) {
  stage = next
  selected = focus
  renderBoard()
}
function reset() {
  pending.forEach(clearTimeout)
  pending = []
  advance('ready', 0)
}
function later(ms, next, focus) {
  pending.push(setTimeout(() => advance(next, focus), ms))
}
function dispatch() {
  advance('running', 0)
  later(1450, 'reviewed', 1)
  later(2900, 'blocked', 2)
}
function approve() {
  advance('testing', 3)
  later(1500, 'done', 3)
}
function button(label, fn, active, cls = '') {
  const item = document.createElement('button')
  item.textContent = label
  item.className = cls
  item.onclick = fn
  if (active !== undefined) item.setAttribute('aria-pressed', String(active))
  return item
}
function renderBoard() {
  const ready = stage === 'ready'
  const finished = stage === 'done'
  const reviewDone = !ready && stage !== 'running'
  const buildDone = reviewDone && stage !== 'reviewed'
  const fixed = buildDone && stage !== 'blocked'
  const names = [t('Design review','设计检查'),t('Build & tests','构建与测试'),t('Mobile cover','移动端封面'),t('Final checks','回归测试')]
  const statuses = [t('To do','待开始'),t('In progress','进行中'),t('Completed','已完成')]
  const state = [reviewDone ? 2 : +!ready, buildDone ? 2 : +!ready, fixed ? 2 : 0, finished ? 2 : +(stage === 'testing')]
  const result = [
    reviewDone ? t('The page has a desktop cover, but the mobile image is missing.','页面已有桌面封面，还缺移动端图片。') : t('Check the cover at desktop and mobile widths.','检查桌面和移动端的封面图。'),
    buildDone ? t('The build succeeded. All 24 existing tests passed. They did not check the mobile cover.','构建成功，已有的 24 项测试通过。这些用例没有检查移动端封面。') : t('Run the build and the existing test suite in a separate session.','在独立会话中检查构建并运行现有测试。'),
    fixed ? t('The sample mobile image is now included.','已补上示例移动端封面。') : t('The design check must finish before the cover can be verified.','完成设计检查后，才能确认移动端封面。'),
    finished ? t('24 of 24 tests passed. The mobile cover is in place. The site is ready for your review.','24 项测试全部通过，移动端封面已就位，等待你验收。') : t('Rerun the tests after the cover is in place. This requires your approval.','封面就位后再跑一次测试，需要你的批准。')
  ]
  if (stage === 'blocked') result[2] = t('The design agent found no cover at 390 px. Add the sample cover before the final test run.','设计子代理发现 390 像素宽的页面没有封面。补上示例图片后再做回归测试。')
  const count = state.filter(x => x === 2).length
  el('counter').textContent = count + ' / 4'
  const progress = document.querySelector('progress')
  progress.value = count
  progress.setAttribute('aria-label', t('Completed tasks','已完成任务'))
  el('goal').textContent = t('Check our website before launch. Flag anything that needs my attention.','发布前检查网站，把需要我处理的问题列出来。')
  const agents = el('agents')
  agents.replaceChildren()
  for (const i of [0,1]) {
    const row = document.createElement('div')
    row.className = 'agent ' + ['','running','done'][state[i]]
    const label = document.createElement('strong')
    label.textContent = names[i]
    const badge = document.createElement('span')
    badge.textContent = state[i] === 2 ? (i ? t('24 passed','24 项通过') : t('1 issue found','发现 1 个问题')) : statuses[state[i]]
    row.append(document.createElement('i'), label, badge)
    agents.append(row)
  }
  const board = el('tasks')
  el('boardTitle').textContent = t('Website launch','网站发布')
  el('views').replaceChildren(...[t('Kanban','看板'),t('List','列表')].map((label,i) =>
    button(label, () => { list = !!i; renderBoard() }, list === !!i)))
  board.className = list ? 'list' : ''
  const previous = new Map([...board.querySelectorAll('.task')].map(card =>
    [card.dataset.id, card.getBoundingClientRect()]))
  board.replaceChildren()
  statuses.forEach((status,lane) => {
    const group = document.createElement('div')
    group.className = 'lane'
    const heading = document.createElement('h3')
    const total = document.createElement('span')
    total.textContent = state.filter(v => v === lane).length
    heading.append(status, total)
    group.append(heading)
    state.forEach((v,i) => {
      if (v !== lane) return
      const card = button(names[i], () => { selected = i; renderBoard(); board.querySelector('[aria-pressed=true]').focus({preventScroll:true}) }, selected === i, 'task')
      card.dataset.id = String(i)
      const note = document.createElement('small')
      note.textContent = status
      if (i === 2 && stage === 'blocked') {
        note.className = 'wait'
        note.textContent = t('Missing asset','缺少图片')
      }
      if (i === 3 && (stage === 'permission' || stage === 'denied')) {
        note.className = 'wait'
        note.textContent = t('Needs approval','等待审批')
      }
      card.append(note)
      group.append(card)
    })
    board.append(group)
  })
  if (window.matchMedia?.('(prefers-reduced-motion: no-preference)').matches) {
    for (const card of board.querySelectorAll('.task')) {
      const before = previous.get(card.dataset.id)
      if (!before) continue
      const after = card.getBoundingClientRect()
      const dx = before.left - after.left, dy = before.top - after.top
      if (dx || dy) card.animate([
        { transform: 'translate(' + dx + 'px,' + dy + 'px)' },
        { transform: 'translate(0,0)' }
      ], { duration: 380, easing: 'cubic-bezier(.22,.78,.26,1)' })
    }
  }
  const title = document.createElement('strong')
  title.textContent = names[selected]
  const related = selected < 2 ? 0 : selected === 2 ? 2 : finished ? 4 : 3
  const label = t('Watch an example · ', '看界面实录 · ') + t(recordings[related][1], recordings[related][2])
  const watch = button('▶ ' + label, () => showExample(related))
  el('detail').replaceChildren(title, result[selected], watch)
  const actions = el('actions')
  actions.replaceChildren()
  const prompt = el('prompt')
  const action = (label,fn,cls) => actions.append(button(label, fn, undefined, cls))
  switch (stage) {
    case 'ready':
      prompt.textContent = t('Start two subagents in parallel.','让两个子代理并行检查。')
      action(t('Dispatch both →','分派两个子任务 →'),dispatch)
      break
    case 'running': case 'reviewed':
      prompt.textContent = t('The two agents work in separate sessions. Select a task for details.','两个子代理各自在独立会话中工作。点选卡片查看详情。')
      break
    case 'blocked':
      prompt.textContent = t('One blocker remains. The mobile page needs a cover.','还有一个阻塞项。移动端页面缺少封面。')
      action(t('Add sample cover →','补上示例封面 →'),()=>advance('permission',3))
      break
    case 'permission':
      prompt.replaceChildren(t('Allow one test run? ','允许执行一次测试吗？ '))
      const command = document.createElement('code')
      command.textContent = 'npm test'
      prompt.append(command)
      action(t('Allow once','仅本次允许'),approve)
      action(t('Deny','拒绝'),()=>advance('denied',3),'minor')
      break
    case 'denied':
      prompt.textContent = t('Denied. The final checks have not run.','已拒绝，回归测试未运行。')
      action(t('Review again','重新审核'),()=>advance('permission',3))
      break
    case 'testing':
      prompt.textContent = t('Running the sample checks…','正在运行示例测试…')
      break
    case 'done':
      prompt.textContent = t('Ready for review. Nothing was published.','可以验收了。没有发布网站。')
      action(t('Watch the interface ↓','查看界面实录 ↓'),()=>el('recordings').scrollIntoView())
  }
}
function scores() {
  const data = [
    ['60 / 78', t('Terminal-Bench 2.1 · local subset','Terminal-Bench 2.1 · 本地子集'),
     t('76.92% passed with DS Flash high and Auto permissions. 51 exited normally and 9 passed verification after timeout.','DS Flash high，自动权限。通过率 76.92%，51 题正常退出，9 题在超时后通过验证。'),
     'https://github.com/bigduu/Bamboo-agent/blob/dev/docs/benchmarks/terminal-bench-2.1-2026-11-15/README.md'],
    ['0.143 ms',t('Warm history reads · P95','历史消息热查询 · P95'),
     t('Down from 14.832 ms. First 100 of 20,000 synthetic messages, 50 in-process requests. Cold read with replay took 60.402 ms. Excludes model time.','从 14.832 ms 降至 0.143 ms。2 万条模拟消息取首页 100 条，进程内热查询 50 次。含回放的冷读取为 60.402 ms，不含模型耗时。'),
     'https://github.com/bigduu/Bamboo-agent/pull/3663'],
    ['92.8%',t('Jiandu · top 3 source recall','简牍 · 前三条来源命中率'),
     t('Jiandu v0.7.0 found at least one labeled source for 436 of 470 answerable LongMemEval-S questions. All sources were found for 73.4%.','简牍 v0.7.0 在 LongMemEval-S 的 470 道可回答问题中，有 436 道命中至少一个标注来源。全部来源找齐的比例为 73.4%。'),
     'https://github.com/bigduu/Jiandu#memory-benchmarks']
  ]
  el('metrics').replaceChildren(...data.map(([value,name,note,href])=>{
    const article = document.createElement('article')
    article.className = 'metric'
    for (const [tag,text] of [['strong',value],['b',name],['p',note],['a',t('Method and results ↗','查看方法和结果 ↗')]]) {
      const node = document.createElement(tag)
      node.textContent = text
      if (tag === 'a') node.href = href
      article.append(node)
    }
    return article
  }))
}
const recordings = [
  ['delegation','Subagents','子代理调度','Follow two subagents to completion and open the design review transcript.','跟进两个子代理的执行进度，展开设计检查会话。'],
  ['kanban','Kanban','任务看板','Open a blocked card and watch the board advance from 25% to 100%.','展开受阻卡片，看进度从 25% 更新到 100%。'],
  ['project','Project tickets','项目工单','Switch from list to board and inspect the evidence for a mobile layout change.','切换列表和看板，核对移动端布局工单的提交证据。'],
  ['approval','Approval','操作审批','Review npm test and grant permission for this run only.','核对 npm test，只允许本次执行。'],
  ['review','Code review','代码审查','Compare files side by side and expand the test output.','并排对比代码变更，展开测试输出。']
]
function recordingImage(scene) {
  const image = new Image()
  image.src = scene[0] + (zh ? '-zh.gif' : '-en.gif') + '?replay=' + Date.now()
  image.alt = t(scene[3],scene[4])
  return image
}
function showExample(index) {
  const scene = recordings[index]
  el('exampleTitle').textContent = t(scene[1],scene[2])
  el('exampleNote').textContent = t(scene[3],scene[4]) + t(' Recorded with sample data.', ' 使用示例数据录制。')
  const replay = () => el('exampleMedia').replaceChildren(recordingImage(scene))
  el('again').onclick = replay
  replay()
  el('example').showModal()
}
function play() {
  const image = recordingImage(recordings[clip])
  el('legend').textContent = image.alt
  el('player').replaceChildren(image)
  el('clips').replaceChildren(...recordings.map((item,i)=>button(t(item[1],item[2]),()=>{clip=i;play();el('clips').children[i].focus({preventScroll:true})},i===clip)))
}
function render() {
  document.documentElement.lang = zh ? 'zh-CN' : 'en'
  document.title = t('Bodhi AI · Interactive tour','菩提 · 交互演示')
  const copy = {
    films:['Recordings','实录'],stats:['Benchmarks','评测'],locale:['简体中文','English'],
    eyebrow:['Interactive demo','交互演示'],title:['Run a pre-launch check','带两个子代理做发布前检查'],
    intro:['Dispatch two subagents, resolve a blocker and decide whether to run the final tests.','分派两项检查，解决阻塞问题，再决定是否允许执行回归测试。'],
    reset:['↺ Reset','↺ 重置'],notice:['Simulation with sample data. No model calls, file edits or commands. The timings illustrate the workflow.','此处为模拟流程，使用示例数据。不会调用模型、修改文件或执行命令，动画时长不代表实测速度。'],
    metricsTitle:['Measured results','实测结果'],sourceLabel:['Three independent benchmarks','三项独立评测'],
    watch:['See it in Lotus Next','看看 Lotus Next 的实际界面'],
    explain:['These browser recordings use the current interface with simulated Bamboo events. Each clip is a separate example.','以下录屏使用真实网页界面和模拟的 Bamboo 事件，每段演示都是独立示例。'],
    replay:['↻ Replay','↻ 重播'],again:['↻ Replay','↻ 重播'],close:['Close','关闭']
  }
  for (const [id,words] of Object.entries(copy)) el(id).textContent = t(...words)
  renderBoard()
  scores()
  play()
}
el('locale').onclick = () => { zh = !zh; render() }
el('reset').onclick = reset
el('close').onclick = () => el('example').close()
el('example').onclose = () => el('exampleMedia').replaceChildren()
el('replay').onclick = play
render()
