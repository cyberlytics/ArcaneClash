// 1) Run npm install
// 2) Run npm test
import { checkValidPassword } from '../register.js';

test('valid password', () => {
  expect(checkValidPassword('SAbcdef123!@')).toBe(true);
});