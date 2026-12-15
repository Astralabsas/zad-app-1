import { assertEquals } from "jsr:@std/assert@1";
import { foresee, Series } from "./foresee.ts";

Deno.test("empty input returns empty array", () => {
  const result = foresee([], 30);
  assertEquals(result, []);
});

Deno.test("series with < 3 points is skipped", () => {
  const series: Series[] = [
    {
      key: "a",
      label: "A",
      points: [
        { day: 0, value: 100 },
        { day: 1, value: 90 }
      ]
    }
  ];
  const result = foresee(series, 30);
  assertEquals(result, []);
});

Deno.test("rising series is skipped", () => {
  const series: Series[] = [
    {
      key: "b",
      label: "B",
      points: [
        { day: 0, value: 10 },
        { day: 1, value: 20 },
        { day: 2, value: 30 }
      ]
    }
  ];
  const result = foresee(series, 30);
  assertEquals(result, []);
});

Deno.test("perfect line gives exact daysLeft and perDay", () => {
  // Value drops by 10 per day. Start at 100.
  // Day 0: 100, Day 1: 90, Day 2: 80
  // Slope = -10. perDay = 10.
  // Last value = 80. daysLeft = floor(80 / 10) = 8.
  // R² = 1. n=3. factor = min(1, 3/7) = 0.428... -> 0.43.
  // confidence = 1 * 0.43 = 0.43.
  const series: Series[] = [
    {
      key: "c",
      label: "C",
      points: [
        { day: 0, value: 100 },
        { day: 1, value: 90 },
        { day: 2, value: 80 }
      ]
    }
  ];
  const result = foresee(series, 30);
  assertEquals(result.length, 1);
  assertEquals(result[0].key, "c");
  assertEquals(result[0].perDay, 10);
  assertEquals(result[0].daysLeft, 8);
  assertEquals(result[0].confidence, 0.43);
});

Deno.test("unsorted input works", () => {
  // Same as above but unsorted
  const series: Series[] = [
    {
      key: "d",
      label: "D",
      points: [
        { day: 2, value: 80 },
        { day: 0, value: 100 },
        { day: 1, value: 90 }
      ]
    }
  ];
  const result = foresee(series, 30);
  assertEquals(result.length, 1);
  assertEquals(result[0].key, "d");
  assertEquals(result[0].perDay, 10);
  assertEquals(result[0].daysLeft, 8);
});

Deno.test("beyond horizon is skipped", () => {
  // Value drops by 1 per day. Start at 100.
  // Day 0: 100, Day 1: 99, Day 2: 98
  // Slope = -1. perDay = 1.
  // Last value = 98. daysLeft = floor(98 / 1) = 98.
  // Horizon = 30. 98 > 30, so skip.
  const series: Series[] = [
    {
      key: "e",
      label: "E",
      points: [
        { day: 0, value: 100 },
        { day: 1, value: 99 },
        { day: 2, value: 98 }
      ]
    }
  ];
  const result = foresee(series, 30);
  assertEquals(result, []);
});

Deno.test("noisy low-R² series is skipped", () => {
  // Create a series with high noise such that R² is low.
  // Points: (0, 100), (1, 50), (2, 100)
  // Mean Y = 250/3 = 83.33
  // Slope:
  // sumX = 3, sumY = 250, sumXY = 0*100 + 1*50 + 2*100 = 250, sumX2 = 0+1+4=5
  // denom = 3*5 - 3*3 = 15 - 9 = 6
  // slope = (3*250 - 3*250) / 6 = 0.
  // Slope is 0, so it's not falling (slope < 0 is false). It gets skipped anyway.
  
  // Let's try a falling but noisy one.
  // (0, 100), (1, 10), (2, 90)
  // sumX = 3, sumY = 200, sumXY = 0 + 10 + 180 = 190, sumX2 = 5
  // denom = 6
  // slope = (3*190 - 3*200) / 6 = (570 - 600) / 6 = -30 / 6 = -5.
  // perDay = 5.
  // Last = 90. daysLeft = floor(90/5) = 18.
  // Intercept = (200 - (-5)*3) / 3 = (200 + 15) / 3 = 215 / 3 = 71.66
  // Predicted:
  // Day 0: 71.66. Res = 100 - 71.66 = 28.33. Res2 = 802.77
  // Day 1: 66.66. Res = 10 - 66.66 = -56.66. Res2 = 3210.44
  // Day 2: 61.66. Res = 90 - 61.66 = 28.33. Res2 = 802.77
  // SSRes = 4815.98
  // SSTot:
  // Mean = 66.66
  // (100-66.66)^2 = 1111.11
  // (10-66.66)^2 = 3210.44
  // (90-66.66)^2 = 544.44
  // SSTot = 4865.99
  // R2 = 1 - 4815.98/4865.99 = 1 - 0.9897 = 0.0103
  // R2 rounded = 0.01
  // n=3, factor = 0.43
  // Confidence = 0.01 * 0.43 = 0.0043 -> 0.00
  // 0.00 < 0.4, so skipped.
  
  const series: Series[] = [
    {
      key: "f",
      label: "F",
      points: [
        { day: 0, value: 100 },
        { day: 1, value: 10 },
        { day: 2, value: 90 }
      ]
    }
  ];
  const result = foresee(series, 30);
  assertEquals(result, []);
});

Deno.test("sort order by daysLeft then key", () => {
  // Series A: daysLeft = 5
  // Series B: daysLeft = 5
  // Series C: daysLeft = 3
  // Expected order: C, A, B (if keys are a, b, c)
  
  // Let's construct specific series.
  // Series "b": perDay=10, last=50 -> daysLeft=5. Points: (0, 70), (1, 60), (2, 50).
  // Series "a": perDay=10, last=50 -> daysLeft=5. Points: (0, 70), (1, 60), (2, 50).
  // Series "c": perDay=10, last=30 -> daysLeft=3. Points: (0, 50), (1, 40), (2, 30).
  
  const series: Series[] = [
    {
      key: "b",
      label: "B",
      points: [
        { day: 0, value: 70 },
        { day: 1, value: 60 },
        { day: 2, value: 50 }
      ]
    },
    {
      key: "a",
      label: "A",
      points: [
        { day: 0, value: 70 },
        { day: 1, value: 60 },
        { day: 2, value: 50 }
      ]
    },
    {
      key: "c",
      label: "C",
      points: [
        { day: 0, value: 50 },
        { day: 1, value: 40 },
        { day: 2, value: 30 }
      ]
    }
  ];
  
  const result = foresee(series, 30);
  assertEquals(result.length, 3);
  assertEquals(result[0].key, "c");
  assertEquals(result[0].daysLeft, 3);
  assertEquals(result[1].key, "a");
  assertEquals(result[1].daysLeft, 5);
  assertEquals(result[2].key, "b");
  assertEquals(result[2].daysLeft, 5);
});
