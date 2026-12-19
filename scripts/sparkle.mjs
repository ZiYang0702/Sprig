import {execFileSync} from 'node:child_process'
import {createHash} from 'node:crypto'
import {existsSync, mkdirSync, readFileSync} from 'node:fs'

const version = '2.11.0'
const digest = '34940e60a4f8a0b1c3bcbb8a6ecc15a0708b55d0b667e9a3bfc732df354bb89e'
const archive = 'Sparkle-' + version + '.tar.xz'
export const sparkle = '.build/sparkle-' + version
const run = (cmd, ...args) => execFileSync(cmd, args, {stdio:['ignore','pipe','inherit']})

export function prepareSparkle() {
  const file = '.build/' + archive
  const valid = () => existsSync(file) && createHash('sha256').update(readFileSync(file)).digest('hex') === digest
  mkdirSync(sparkle, {recursive:true})
  if (!valid()) {
    run('curl','-q','-fsSL','--proto','=https','--retry','2','--max-time','600','-o',file,
      'https://github.com/sparkle-project/Sparkle/releases/download/' + version + '/' + archive)
    if (!valid()) throw Error('Sparkle archive checksum mismatch')
  }
  run('tar','-xf',file,'-C',sparkle)
  run('codesign','--verify','--strict','--deep',sparkle + '/Sparkle.framework')
}

export function embedSparkle(contents) {
  prepareSparkle()
  const frameworks = contents + '/Frameworks'
  mkdirSync(frameworks, {recursive:true})
  run('ditto',sparkle + '/Sparkle.framework',frameworks + '/Sparkle.framework')
  return ['-F',frameworks,'-framework','Sparkle','-Xlinker','-rpath','-Xlinker','@executable_path/../Frameworks']
}
