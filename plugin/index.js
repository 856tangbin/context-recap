import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'

const SKILL_FILE = fileURLToPath(new URL('./skill/SKILL.md', import.meta.url))
const AGENTS_BEGIN = '<!-- context-recap:begin -->'

const INSTRUCTION = `## 会话卡片（context-recap）

实质性工作回合结束时，更新本会话卡片 \`<工作区根>/.context-recap/<DSH_SESSION_ID>.md\`：
frontmatter（session、title、status=doing|blocked|done、updated、next）+ 三段正文（目标、进度、下一步），正文不超过 10 行。
已存在则只改有变化的行，不要整卡重写。不要展示卡片、不要调用 sidebar_open、不要在正文复述摘要——右侧栏「看板」会聚合所有未归档会话。
纯寒暄、单步确认和任务未结束的中间回合跳过。详细格式见 context-recap 技能。`

function splitFrontmatter(text) {
  const match = /^---\r?\n([\s\S]*?)\r?\n---\r?\n?/.exec(text)
  if (!match) return undefined
  const meta = {}
  for (const line of match[1].split(/\r?\n/)) {
    const at = line.indexOf(':')
    if (at > 0) meta[line.slice(0, at).trim()] = line.slice(at + 1).trim()
  }
  return { meta, body: text.slice(match[0].length).trim() }
}

function readSkill() {
  const parsed = splitFrontmatter(readFileSync(SKILL_FILE, 'utf8'))
  if (!parsed) return undefined
  const { name, description } = parsed.meta
  if (!name || !description || !parsed.body) return undefined
  return { name, description, content: parsed.body }
}

function agentsBlockPresent() {
  try {
    const home = process.env.DSH_HOME
    if (!home) return false
    return readFileSync(join(home, 'AGENTS.md'), 'utf8').includes(AGENTS_BEGIN)
  } catch {
    return false
  }
}

export const inject = ['skills', 'systemPrompt']

export function apply(ctx) {
  try {
    const skill = readSkill()
    if (skill) ctx.effect(() => ctx.skills.register(skill), 'context-recap: embedded skill')
  } catch {}

  if (agentsBlockPresent()) return

  try {
    ctx.effect(
      () => ctx.systemPrompt.section({ name: 'context-recap:card-rule', order: 9500, text: INSTRUCTION }),
      'context-recap: card rule',
    )
  } catch {}
}
