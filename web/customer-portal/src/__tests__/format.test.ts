import { maskAccountNumber, productName, sortCode } from '../utils/format';

describe('format', () => {
  it('adds dashes to a sort code', () => {
    expect(sortCode('401261')).toBe('40-12-61');
  });

  it('masks all but the last four digits', () => {
    expect(maskAccountNumber('12345678')).toBe('••••5678');
  });

  it('names known products', () => {
    expect(productName('ISA')).toBe('Cash ISA');
  });
});
