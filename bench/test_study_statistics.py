import math
import unittest

from study_statistics import ratio_interval


class PairedRatios(unittest.TestCase):
    def test_large_effect_survives_ten_percent_spread(self):
        result = ratio_interval([1.] * 30, [.15 * math.exp(x) for x in [-.1, 0, .1] * 10])
        self.assertAlmostEqual(result['ratio'], .15)
        self.assertLess(result['ci95_high'], 1)
        self.assertEqual(result['direction'], 'faster')

    def test_neutral_and_inverse(self):
        a, b = [1.] * 30, [math.exp(x) for x in [-.1, 0, .1] * 10]
        result, inverse = ratio_interval(a, b), ratio_interval(b, a)
        self.assertEqual(result['direction'], 'inconclusive')
        self.assertAlmostEqual(result['ci95_low'], 1 / inverse['ci95_high'])
        self.assertAlmostEqual(result['ci95_high'], 1 / inverse['ci95_low'])

    def test_known_three_pair_interval(self):
        result = ratio_interval([1., 1., 1.], [math.exp(-1), 1., math.exp(1)])
        half = 4.302652729911275 / math.sqrt(3)
        self.assertAlmostEqual(result['ci95_low'], math.exp(-half))
        self.assertAlmostEqual(result['ci95_high'], math.exp(half))

    def test_zero_spread_and_invalid_pairs(self):
        self.assertEqual(ratio_interval([1.] * 3, [.5] * 3)['direction'], 'unresolved-spread')
        for a, b in [([1.]*3, [1.]*2), ([1.]*3, [0.]*3), ([1.]*3, [math.nan]*3)]:
            with self.assertRaises(ValueError):
                ratio_interval(a, b)


if __name__ == '__main__':
    unittest.main()
