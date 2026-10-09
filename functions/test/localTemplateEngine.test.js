const { expect } = require("chai");
const { generateLocalCaptions } = require("../src/captions/localTemplateEngine");

describe("generateLocalCaptions (Phase 1 zero-cost fallback)", () => {
  it("fills {topic} into every returned caption", () => {
    const captions = generateLocalCaptions({ topic: "my new cafe", style: "Funny", platform: "Instagram" });
    expect(captions).to.have.length.greaterThan(0);
    captions.forEach((c) => {
      expect(c.text).to.include("my new cafe");
      expect(c.text).to.not.include("{topic}");
    });
  });

  it("respects the platform hashtag count", () => {
    const captions = generateLocalCaptions({ topic: "launch day", style: "Viral", platform: "X" });
    captions.forEach((c) => expect(c.hashtags.length).to.be.at.most(2));
  });

  it("falls back to Casual templates for an unknown style", () => {
    const captions = generateLocalCaptions({ topic: "test", style: "NotAStyle", platform: "Instagram" });
    expect(captions).to.have.length.greaterThan(0);
  });
});
