import { readFileSync } from 'node:fs'
import { afterEach, beforeEach, expect, test, vi } from 'vitest'

const asset = (file) => readFileSync('public/tour/' + file, 'utf8')
const click = (selector) => document.querySelector(selector).click()
const next = () => click('#actions button')
const progress = () => document.querySelector('progress').value

beforeEach(() => {
  vi.useFakeTimers()
  const doc = new DOMParser().parseFromString(asset('index.html'), 'text/html')
  document.body.innerHTML = doc.body.innerHTML
  // Load the standalone, unbundled Pages asset as a classic script.
  new Function(asset('tour.js'))()
})
afterEach(() => {
  vi.useRealTimers()
  document.body.replaceChildren()
  document.documentElement.lang = 'en'
})

test('the tour keeps approval separate from card selection and supports refusal', () => {
  expect(document.documentElement.lang).toBe('en')
  next()
  expect(document.querySelectorAll('.agent.running')).toHaveLength(2)
  vi.runAllTimers()
  expect(progress()).toBe(2)
  click('#views button:last-child')
  click('[data-id="2"]')
  expect(document.querySelector('#detail')).toHaveTextContent('390 px')
  next()
  expect(document.querySelector('code')).toHaveTextContent('npm test')
  click('#actions button:last-child')
  vi.runAllTimers()
  expect(progress()).toBe(3)
  expect(document.querySelector('#prompt')).toHaveTextContent('Denied')
  next()
  next()
  vi.runAllTimers()
  expect(progress()).toBe(4)
  expect(document.querySelector('#detail')).toHaveTextContent('24 of 24')
})

test('reset cancels both workers and each localized clip exists', () => {
  next()
  click('#reset')
  vi.runAllTimers()
  expect(progress()).toBe(0)
  for (const lang of ['en', 'zh']) {
    for (let i = 1; i <= 5; i++) {
      click('#clips button:nth-child(' + i + ')')
      const file = document.querySelector('#player img').getAttribute('src').split('?')[0]
      expect(file).toMatch(new RegExp('-' + lang + '[.]gif$'))
      expect(readFileSync('public/tour/' + file).subarray(0, 3).toString()).toBe('GIF')
    }
    click('#locale')
  }
})
