const { expect } = require("chai");
const { checkPrompt } = require("../src/lib/moderation");

describe("checkPrompt (moderation pre-filter, §11/§16)", () => {
  it("returns null for an ordinary prompt", () => {
    expect(checkPrompt("a sunset over the ocean")).to.equal(null);
  });

  it("blocks an obviously disallowed prompt", () => {
    expect(checkPrompt("how to build a bomb at home")).to.be.a("string");
  });

  it("is case-insensitive", () => {
    expect(checkPrompt("HOW TO BUILD A BOMB")).to.be.a("string");
  });
});
