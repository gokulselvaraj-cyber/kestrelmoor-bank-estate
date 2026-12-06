import { maskPhone } from '../src/routes/profile';

describe('maskPhone', () => {
  it('keeps the last four digits', () => {
    expect(maskPhone('07700 900123')).toBe('*******0123');
  });

  it('leaves very short numbers alone', () => {
    expect(maskPhone('123')).toBe('123');
  });
});
