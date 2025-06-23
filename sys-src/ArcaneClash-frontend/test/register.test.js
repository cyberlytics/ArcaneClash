// 1) Run npm install
// 2) Run npm test
import { checkValidPassword } from '../register.js';

test('valid password', () => {
  // valid password
  expect(checkValidPassword('SAbcdef123!@')).toBe(true);
});
test ('invalid password',() => {
  //password empty
  expect(checkValidPassword("                ")).toBe(false);
  //password too short
  expect(checkValidPassword('S!a22')).toBe(false);
  //password too long 
  expect(checkValidPassword('S!a22123456789123456789123456789123456789')).toBe(false);
  //password contains space 
  expect(checkValidPassword('SAbcdef 123!@')).toBe(false);
  //password doesn't contain number
  expect(checkValidPassword('SAbcdefghij!@')).toBe(false);
  //password doesn't contain capital letter
  expect(checkValidPassword('12sabcdefghij!@')).toBe(false);
  //password doesn#t contain special character 
  expect(checkValidPassword('12sabcdefghijAA')).toBe(false);
});

import { checkPasswordMatch } from '../register.js';

test("passwords match", () => {
  expect(checkPasswordMatch("SAbcdef123!@", "SAbcdef123!@")).toBe(true);
});
test("passwords don't match", () =>{
  expect(checkPasswordMatch("SAbcdef123!@", "SAbcdef456!@")).toBe(false);
  expect(checkPasswordMatch("SAbcdef456!@", "SAbcdef123!@")).toBe(false);
});

import { checkValidUsername } from '../register.js';
test("valid username", () =>{
  expect(checkValidUsername("MaxMustermann")).toBe(true);

});
test("invalid username", () =>{
  // username too short 
  expect(checkValidUsername("PC")).toBe(false);
  //username too long
  expect(checkValidUsername("MaxMustermannIstDerBesteGamerAufDerWelt")).toBe(false);
});

import { showPopup } from '../register.js';
// source: https://testing-library.com/docs/ecosystem-jest-dom/
test("show popup", () =>{

  document.body.innerHTML = `<div id="server-feedback" class="hidden"></div>`;
  const serverFeedback = document.getElementById("server-feedback");
  let message = "Popup visible";
  showPopup(message);

  expect(serverFeedback.textContent).toBe("Popup visible");
  expect(serverFeedback.classList.contains('visible')).toBe(true);
  expect(serverFeedback.classList.contains('hidden')).toBe(false);
});

import { hidePopup } from '../register.js';
test("hide popup", () =>{

  document.body.innerHTML = `<div id="server-feedback" class="visible"></div>`;
  const serverFeedback = document.getElementById("server-feedback");
  hidePopup();
  expect(serverFeedback.classList.contains('visible')).toBe(false);
  expect(serverFeedback.classList.contains('hidden')).toBe(true);
});

import { changeIcon } from '../register.js';
test ('icon change if valid input', () =>{
  document.body.innerHTML =`<span class="icon"><i id="testIcon" class="fa-solid fa-lock"></i></span>`
  const iconElement = document.getElementById("testIcon");
  changeIcon(iconElement, true);
  expect(iconElement.classList.contains('valid')).toBe(true);
});
test ('icon change if invalid input', () =>{
  document.body.innerHTML =`<span class="icon"><i id="testIcon" class="fa-solid fa-lock"></i></span>`
  const iconElement = document.getElementById("testIcon");
  changeIcon(iconElement, false);
  expect(iconElement.classList.contains('valid')).toBe(false);
});

// source: https://www.codementor.io/@chihebnabil/complete-guide-to-mocking-fetch-in-jest-2lejnjl4bs

import { checkUsernameBackend } from '../register.js';
beforeEach(() => {
  global.fetch = jest.fn();
});

afterEach(() => {
  jest.clearAllMocks();
});

test('returns valid username', async () => {
  fetch.mockResolvedValueOnce({
    ok: true,
    json: async () => ({ valid: true }),
  });
  const result = await checkUsernameBackend('TestUser');
  expect(result).toBe(true);
});

test('taken username', async () => {
  global.showPopup = jest.fn();
  fetch.mockResolvedValueOnce({
    ok: true,
    json: async () => ({ valid: false, reason: 'taken' }),
  });

  const result = await checkUsernameBackend('usernameTaken');
  expect(result).toBe(false);

});
test('invalid length username', async () => {
  global.showPopup = jest.fn();
  fetch.mockResolvedValueOnce({
    ok: true,
    json: async () => ({ valid: false, reason: 'length' }),
  });

  const result = await checkUsernameBackend('PC');
  expect(result).toBe(false);

});
test('backend not available', async () => {
  global.showPopup = jest.fn();
  fetch.mockResolvedValueOnce({
    ok: false
  });
  const result = await checkUsernameBackend('MaxMustermann');
  expect(result).toBe(false);

});