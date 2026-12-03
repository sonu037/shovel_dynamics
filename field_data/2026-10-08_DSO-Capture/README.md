# DSO-Capture: field-visit oscilloscope captures, 8–9 October 2026

## Provenance

- **Source:** Google Drive folder "DSO-Capture", shared by "PhD Storage" (the lab's shared Drive
  account) with this project's user. Share notice received 25 November 2026, 13:43.
- **Drive folder:** <https://drive.google.com/drive/folders/1ct2dnZNEVqXpl_D1hYS5imuRk2Yx6j6j>
- **Downloaded:** 3 December 2026, via the Google Drive connector, file by file.
- **Mirror rule:** the folder structure and every file name are as on Drive. Nothing was renamed,
  edited or dropped, duplicates included.
- **Check:** all 102 files match their Drive byte size. Each file's SHA-256 is in the table
  below. Total 82,967,223 bytes.

## What the captures are

- **Instrument:** single-channel digital storage oscilloscope.
  - Each capture is one waveform `.csv` and/or one settings `.txt`.
  - CSV layout: two header lines (`x-axis,1` / `second,Volt`), then time [s] and voltage [V].
    `2a10.csv`, for example, has 50,000 samples over −50 ms to +50 ms.
- **Channel:** Ch 1 only; 10:1 probe, DC coupled, 1 MΩ, edge trigger on Ch 1.
- **Settings `.txt`:** the scope's on-screen measurements (frequency and peak-to-peak: mean, min,
  max, standard deviation, count).

Most captures use 2 V/div and 10 ms/div, a 100 ms window. These differ:

| Capture | Time base | Vertical |
|---|---|---|
| `Crowd_08_Oct/scope_1` | 500 ms/div | 2 V/div |
| `Propel*/2a1` | 5 ms/div | 1 V/div |
| `Propel*/2a2`, `2a3` | 20 ms/div | 1 V/div |
| `Propel*/2a4` | 20 ms/div | 200 mV/div |
| `Propel-and-Hoist-09-Oct/2a` | **500 ns/div** | **50 V/div** |
| `Swing-08-Oct/scope_66` | 50 ms/div | 2 V/div |

`2a` (500 ns/div, 50 V/div) looks like a set-up or test shot, not a motion record. This is to be
confirmed with the sender.

## Folders

| Folder | Files | Content |
|---|---|---|
| `Crowd_08_Oct` | 14 | `scope_1`–`scope_66` (not consecutive) |
| `Swing-08-Oct` | 12 | `scope_40`–`scope_66` (not consecutive) |
| `Propel-09-Oct` | 15 | `2a1`–`2a7` (csv + txt) + `original_save_times.csv` |
| `Hoist-09-Oct` | 23 | `2a8`–`2a18` (csv + txt) + `original_save_times.csv` |
| `Propel-and-Hoist-09-Oct` | 38 | `2a`, `2a1`–`2a18` (csv + txt) |

`original_save_times.csv` gives the CSV save time of each capture. It contains:
- epoch seconds;
- the same time as `csv_saved_utc_as_file_clock`, i.e. the scope/PC file clock, which is not
  confirmed as UTC;
- the gap to the previous capture.

On that clock:
- Propel `2a1`–`2a7` were saved 2026-10-08 22:23:00 to 22:36:04;
- Hoist `2a8`–`2a18` were saved 22:46:36 to 22:52:14, mostly 30 s apart.

If the clock was in UTC, those times are 9 October, 03:53–04:22 IST, which matches the "09-Oct"
folder names.

## Issues found (nothing was deleted or changed)

1. **Byte-identical copies.** These copies are byte-identical (SHA-256 equal):
   - `Propel-09-Oct` and `Hoist-09-Oct` are copies of files in `Propel-and-Hoist-09-Oct`:
     - `2a1`–`2a7` sit in Propel;
     - `2a8`–`2a18` sit in Hoist.

     Only `2a.csv` / `2a.txt` exist only in `Propel-and-Hoist-09-Oct`.
   - `Crowd_08_Oct/scope_1 2.csv` = `scope_1.csv`, and `scope_16 2.csv` = `scope_16.csv`.
   - `scope_61.csv` and `scope_66.csv` are identical in `Crowd_08_Oct` and `Swing-08-Oct`, so
     each is filed under both motions. Which motion is right is unknown.
   - Ten `.txt` files are byte-identical to each other:
     - `2a5`–`2a9` in Propel-and-Hoist;
     - their copies in Propel and Hoist.

     They hold identical measurement statistics, so the scope's measurement buffer was probably
     not reset between captures. Their statistics are not per-capture.

   Unique content: 58 distinct SHA-256 values among the 102 files.
2. **Missing pairs.**
   - Waveform without settings:
     - Crowd `scope_16`, `22`, `25`, `28`, `39`, `42`, `61`, `66`;
     - Swing `scope_45`, `46`, `59`, `61`, `64`.
   - Settings without waveform:
     - Crowd `scope_35`, `56`;
     - Swing `scope_40`, `55`, `60`.
3. **Date.** `Crowd_08_Oct/scope_1` (and its copy) was created on Drive on 5 October 2026,
   before the visit. Its time base (500 ms/div) also differs from the rest.
4. **No metadata on the signal.** Nothing in the folder states what was probed. This could be
   motor current, armature voltage, a tachometer, or a shunt or transducer output. Nothing gives
   the scaling to physical units (A, V, N m, rpm). There is also no machine or shovel ID, and no
   statement of which motor or drive each folder refers to.

## Questions for the sender (before any use in M2/M3)

1. What signal is on Ch 1 in each folder? Through which sensor, and with what gain (V per A,
   V per V, V per rpm)?
2. Which shovel and which drive (hoist, crowd, swing, propel motor or converter)?
3. Is the file clock UTC or IST?
4. Are the Crowd/Swing `scope_61` and `scope_66` crowd or swing records?
5. Is `2a` (500 ns/div, 50 V/div) a test shot?
6. Are there operator logs or video that give the bucket state (digging, hoisting, swinging) at
   each capture time?

## File table

Drive ID, Drive creation time, byte size (equal to the Drive size for every file) and SHA-256.

| Path | Drive ID | Created (Drive) | Bytes | SHA-256 |
|---|---|---|---|---|
| `Crowd_08_Oct/scope_1 2.csv` | `16HXxpbLlKwx0doxUOUrzDkZT0-uoknDF` | 2026-10-05T21:33:30Z | 1010082 | `0088be1624489668d32fc58f24308026dc2426191037af2214464697fd7bbff8` |
| `Crowd_08_Oct/scope_1.csv` | `1rrZ0PBMIpSRWQErdAgFG-fz_LkGnIxVM` | 2026-10-05T21:33:30Z | 1010082 | `0088be1624489668d32fc58f24308026dc2426191037af2214464697fd7bbff8` |
| `Crowd_08_Oct/scope_1.txt` | `1leDkagXAiUKnkg1MKkx4nCduskLDReLQ` | 2026-10-05T21:33:30Z | 512 | `e606b7d12db34d76110a6732f33c17f18672cb70c57de31a3ed5912a20e7cda2` |
| `Crowd_08_Oct/scope_16 2.csv` | `1VrlbM2thIbh145Mss_DPg3SUr350mTsE` | 2026-10-07T22:46:06Z | 1568175 | `62f91f3368fb67ec11fa95807b0a23578a1f94f38cef39be925bcfab7dd86699` |
| `Crowd_08_Oct/scope_16.csv` | `1a5tNc9MKTeZN9PyJbgFTQTqpxCBVu4bk` | 2026-10-07T22:46:06Z | 1568175 | `62f91f3368fb67ec11fa95807b0a23578a1f94f38cef39be925bcfab7dd86699` |
| `Crowd_08_Oct/scope_22.csv` | `10xaG7rP-ZNrs_PcxoMt78_hD_Y8R8byK` | 2026-10-07T22:50:36Z | 1565198 | `73d79a3f782c46b248cdfcccf130853ad6f2bc833f09fab4d328c38b7b18abdc` |
| `Crowd_08_Oct/scope_25.csv` | `1sF65BnLWF2Zf9ZxV6Itg3_G_IoDtR4vg` | 2026-10-07T22:52:22Z | 1568975 | `c0ddb08195f232ed3a533e66fa23e86792f39e7008cca2cedcf49a66852d5e0c` |
| `Crowd_08_Oct/scope_28.csv` | `1QpZNxPInBxXJli0ZdD1AEFYl4wQM9CLp` | 2026-10-07T22:54:18Z | 1566998 | `401c26d3e0bf4e4b7d85b7ff1d0c629e63a945f4a7123b88d1b3cdc3828ae034` |
| `Crowd_08_Oct/scope_35.txt` | `1EslP6s7Kbzwb0MRc7w1IHBbONu9TdsAe` | 2026-10-07T22:59:18Z | 609 | `bb6ed9d4bec9ac752d04b73da3babc05d69a463b80eaf660c4967a666a055355` |
| `Crowd_08_Oct/scope_39.csv` | `1YmPewaC5V6nLu7SYYY9bkkYf3G5BgD6j` | 2026-10-07T23:09:16Z | 1582041 | `6444e5d555df4328acfbde6053c17ee9ad163dead6364250971f6111275a56d9` |
| `Crowd_08_Oct/scope_42.csv` | `1a_3A_CJQcjj2VKEUpApHytWURS4viI8S` | 2026-10-07T23:11:34Z | 1580549 | `557883eca092396e924e82e48674919d4b8c7153b4b76bab56275d44f5952699` |
| `Crowd_08_Oct/scope_56.txt` | `1NIkFNe0g-P-V3d2C35zgiKtGsL4UPqBF` | 2026-10-07T23:20:18Z | 609 | `dcd9767f317511f8e5d7cbd173cf5004585e7de56e7dcaab3c736fbb552fbbe6` |
| `Crowd_08_Oct/scope_61.csv` | `1Jq6r-a24F1m-rPND2aR_At-T8OoTxRze` | 2026-10-07T23:23:46Z | 1581043 | `26c332bf15b0a808c82586dda023dc883618ed0ede6116e15e24e72146c51024` |
| `Crowd_08_Oct/scope_66.csv` | `18G3Uaey7XSzLQHWI42gDACP75Dvwc7U7` | 2026-10-07T23:37:44Z | 1420831 | `fd295773ecaf18eb26f5026579c5064a626645143948a2baf5f335da90c3eea2` |
| `Hoist-09-Oct/2a10.csv` | `14V8J9bvSfwh_MPoK1yYCOArZWZ5WSYk7` | 2026-10-10T08:27:41.434Z | 1582156 | `44a7c2b8d16cdffef7469f95572e7832ccc59deac67fa2cfa07e71f5d1795bf9` |
| `Hoist-09-Oct/2a10.txt` | `1j0HaMtR5vyRsEqueowuqTw2W_ZJv8VMT` | 2026-10-10T08:27:41.926Z | 596 | `6abc8078c8bc5f0835473fe7b67da2cf22277fe08301d6f5acd9e3b9548ab33a` |
| `Hoist-09-Oct/2a11.csv` | `18bwnsdVsCcPpFdfIwWeiUrdx8PRdAdMC` | 2026-10-10T08:27:42.676Z | 1577869 | `8e14ce55a5a86858578d96aacaa48d877c7ec9c4ef9599d7466e364ba15ef132` |
| `Hoist-09-Oct/2a11.txt` | `1_0MK-nQPAOwBB6Su_PGxzU_neQgXoWT9` | 2026-10-10T08:27:43.273Z | 598 | `c7afad2341d3d3aeee2281dd96735ef7a627da95c0a7cf36246b69040beb25dd` |
| `Hoist-09-Oct/2a12.csv` | `1CEH-BIgZJJChIwEuTOIEODkKOQHF6Fgo` | 2026-10-10T08:27:44.076Z | 1580312 | `c02894f91733187ebed8120b7799960c07ed5275941900c1c4ed4131b9a07bd9` |
| `Hoist-09-Oct/2a12.txt` | `1zAJGh-9rvG8Dkz0hYM0eNU9SZv4jEqQE` | 2026-10-10T08:27:44.671Z | 598 | `a824eca357ab62a3b2ec3bd92bb65317a8b127e80114447123ffed186923d27d` |
| `Hoist-09-Oct/2a13.csv` | `1ZwIe7K19PHSu_LuLekEj4-KBhu2xZ2dx` | 2026-10-10T08:27:45.435Z | 1566800 | `d9aa560f3d0cbd5b79653ba3ef6a1e7bd72325c8bc83b423945fda8825238e24` |
| `Hoist-09-Oct/2a13.txt` | `1zjhL7eDJfm-SI5SGPU2sFle6BINwcHyk` | 2026-10-10T08:27:45.937Z | 601 | `4db5e34232a13a9f91538f47eb9e35a8a6394ff0bc8ee622c28a1ce03ae6be9e` |
| `Hoist-09-Oct/2a14.csv` | `1ceuIFD_2t9X0E05AEbfENp-3ry4o9a4c` | 2026-10-10T08:27:46.726Z | 1576033 | `4a358babb7f65048f4b12ae51bb8efb7fe61c6045b32ff309578000c7684f13f` |
| `Hoist-09-Oct/2a14.txt` | `1iVWi8dqNLc3u5IxTY4m_7UjrFT9-5l52` | 2026-10-10T08:27:47.241Z | 598 | `2c8b94c8f52ba44064da44209310828306da76589eab5f715900ccb4e1c3bada` |
| `Hoist-09-Oct/2a15.csv` | `1H1f2CCzgo7_xqCOfHC5052WCcZiddEcF` | 2026-10-10T08:27:47.929Z | 1541956 | `78a92a05e3620fa024059c1d8eb67c80d7588211b57acbbe13a07c11c4d84c46` |
| `Hoist-09-Oct/2a15.txt` | `10nbM5ELs1lxPOBOWqZvfvLGZc94txKG_` | 2026-10-10T08:27:48.440Z | 598 | `c4b26f87ba8a592a6d7175291fd7e26092f72a103a95c09cd98561bda564fd3a` |
| `Hoist-09-Oct/2a16.csv` | `1g7KNdLvELM1xZxNQvw-2jC5WLJ7kuIV-` | 2026-10-10T08:27:49.195Z | 1580227 | `756403c47d2e169577fd7d1b8a3a9e4900f47952fe3327242f304b12f8bc0810` |
| `Hoist-09-Oct/2a16.txt` | `1j3AKYZBWdQGoEX44I7kQvDVMTx8TSRTS` | 2026-10-10T08:27:49.765Z | 601 | `5259dd25706e26bb02d908ea9a4b15091dc3bbeb650b75105c68c214e9da524c` |
| `Hoist-09-Oct/2a17.csv` | `1nTSbgvHgLlWGDMPeAA9H5S5RA-T5Yb8C` | 2026-10-10T08:27:51.783Z | 1583928 | `e4d973b94546ca4436f98529560aaa8869f4fc11895915598a884619299279bb` |
| `Hoist-09-Oct/2a17.txt` | `1888DwOukh1U38fV2trL8c-ECthy2Ofcg` | 2026-10-10T08:27:52.359Z | 601 | `a5f79377ca9d4951c122362167ed9100dc688d35448f92516d107701c8aa6582` |
| `Hoist-09-Oct/2a18.csv` | `10HWexIcIvg7afQjCBR6Gft3RHDAeS6GK` | 2026-10-10T08:27:53.293Z | 1578476 | `83324d40849b102e21bd98c63a400a4f12a62d133dd6556d49e3ca04ae993d09` |
| `Hoist-09-Oct/2a18.txt` | `1Oo6iQNaUR4iAPB3T3QYjNgZ4AiW3pOeI` | 2026-10-10T08:27:53.862Z | 604 | `5f8fedd96d0fe53894e642cbd1ddf769734fcd7ecf1d17c34f6612e9ea7d5271` |
| `Hoist-09-Oct/2a8.csv` | `1dTbldGQ2V9e2sR8Q8Gm37UH61aZQusJ3` | 2026-10-10T08:27:38.549Z | 1577274 | `37a01a65d7130aa0150ffaa025d8865cdb956c276dabae1460c0021c2b456fb8` |
| `Hoist-09-Oct/2a8.txt` | `15N4OdTXnTAlXhJSUQPIPvV7D4UxuwWmt` | 2026-10-10T08:27:39.276Z | 403 | `38e509cc7418ee6278da32cfc9789136695fb64774725565bb64246f49c0a0f6` |
| `Hoist-09-Oct/2a9.csv` | `14G7EHemHJDgbUmKW1Zf7_4K42roNoBYl` | 2026-10-10T08:27:40.060Z | 1580164 | `e319a0ff7880816dddb76215b278b0b953f49be91c9ef52e2ace6a072b36a190` |
| `Hoist-09-Oct/2a9.txt` | `1hNUMA_f_loZkMqs_tALyKlptMyshnLFB` | 2026-10-10T08:27:40.567Z | 403 | `38e509cc7418ee6278da32cfc9789136695fb64774725565bb64246f49c0a0f6` |
| `Hoist-09-Oct/original_save_times.csv` | `1kEq07u51bZhp7vGgZ-e9ngd1n-rlKE-f` | 2026-10-10T08:28:14.462Z | 542 | `e12d0a9ead1b4cf342507a7fd1d7ec5feb0b950da53fb7313da388899507dd92` |
| `Propel-09-Oct/2a1.csv` | `1oODNr1sIKtkyOTtkx6On9k1ddZP4fjyF` | 2026-10-10T08:27:29.538Z | 1375694 | `43ad384b3176beef252e0ac4bfa09b61c2d4c904eb87ac1b89cdac573ecfbbdb` |
| `Propel-09-Oct/2a1.txt` | `171iSqGy2TRuK_g4iuYPFpBeccbeMoHu_` | 2026-10-10T08:27:30.027Z | 594 | `cbfddccb926e353bb36a61420c93ad601b178f0ee9214adfaf36bee9d44925cb` |
| `Propel-09-Oct/2a2.csv` | `1WbuKKAl8VdvrAhrKc6MT7RKGs2Znv2pC` | 2026-10-10T08:27:30.803Z | 1460815 | `082b65633f3b48db2203b5374030881ea0cf7a8c130b2c0062fd2cc21159df64` |
| `Propel-09-Oct/2a2.txt` | `1SqnVpggPp3fQcrv0A4r5D2OkQiBrJr0X` | 2026-10-10T08:27:31.338Z | 602 | `fa2d9cd6afa78a39296564299e397d3f06c11058fe78704f8cd38e0f50b35a08` |
| `Propel-09-Oct/2a3.csv` | `1Av1eKz0gpjt51YqDncnEVo5p9AVwZTJQ` | 2026-10-10T08:27:32.066Z | 1587719 | `f3872f1bccaeab782df454fe437c5accf8f90ed13583609632e60e05da659866` |
| `Propel-09-Oct/2a3.txt` | `1J8xZZPNzLr9V-pD7j-E5o7WT2T5MnT8b` | 2026-10-10T08:27:32.568Z | 593 | `2f52be8bc4ce90ad2c09066981477b098cbf165426ea2519ad7e9ae188948e0d` |
| `Propel-09-Oct/2a4.csv` | `1_4035v98JKt3O5WGdmJ9pXCBB0Oew6sx` | 2026-10-10T08:27:33.234Z | 1492018 | `04d5d5993bfbd394ffced733e3748b03b04f71ca9e1de44a83ced3cc748dd777` |
| `Propel-09-Oct/2a4.txt` | `1kU75GFu7O_s4tPSES0yg8pHQmJ0ZPGge` | 2026-10-10T08:27:33.767Z | 600 | `9b7abadff21b1e4e833130a2682ab5925b3127e0846f5a967c90094b664daf45` |
| `Propel-09-Oct/2a5.csv` | `1ovpztZ0ndPAC6rsBcFzt21sIP57LuPqn` | 2026-10-10T08:27:34.595Z | 1473244 | `3b776bb9bf71bba27ef282930ece9691812491aff5333b35ebb1ddbd3fad6199` |
| `Propel-09-Oct/2a5.txt` | `1PRnwm6nq2wsdA_zSwyrTxtxFqoyWtEME` | 2026-10-10T08:27:35.114Z | 403 | `38e509cc7418ee6278da32cfc9789136695fb64774725565bb64246f49c0a0f6` |
| `Propel-09-Oct/2a6.csv` | `1jM2QjsHQ6t2vwdQGe9j9UIcM10BwUnkU` | 2026-10-10T08:27:35.919Z | 1531885 | `a3bc18240468e3b678da36c56f6da36eba76fdc4659b89d37c67f510f8904738` |
| `Propel-09-Oct/2a6.txt` | `17ZZCEZGcQLvXR-rdJTEh52q0Ded6VBMk` | 2026-10-10T08:27:36.474Z | 403 | `38e509cc7418ee6278da32cfc9789136695fb64774725565bb64246f49c0a0f6` |
| `Propel-09-Oct/2a7.csv` | `1b67_V4xjeh13jswPvJ-8qUaPopjt1O6B` | 2026-10-10T08:27:37.294Z | 1574675 | `adc48d0b0ad8ef19e531bacb1e8dd114dbfdef26fd505f9ea03392a865a70efc` |
| `Propel-09-Oct/2a7.txt` | `1uTZFv2-vq9-GakNoPlU05wvpcaPIho7g` | 2026-10-10T08:27:37.818Z | 403 | `38e509cc7418ee6278da32cfc9789136695fb64774725565bb64246f49c0a0f6` |
| `Propel-09-Oct/original_save_times.csv` | `17BGVQm5LgwiWRcc5RerET4I99nYn_RVQ` | 2026-10-10T08:28:13.936Z | 379 | `c07e94984ccf9dc7195229f641c32220e5fbaa3564f9ba4d574735ce318a40df` |
| `Propel-and-Hoist-09-Oct/2a.csv` | `1928RHtgsoq1wf2xovdx61_Td511dN8SY` | 2026-10-08T22:14:12Z | 355559 | `db4be1c45a06c282639c5301197b05b2612474b0c044f2a8d1d7424b6514d927` |
| `Propel-and-Hoist-09-Oct/2a.txt` | `1xa83R2yp_zYiTV5jQaZzasW52L2rQHAS` | 2026-10-08T22:14:12Z | 555 | `c57b06c189fd628c7a7286949da0e01b8db7f7efb4b029fced948065135fb70f` |
| `Propel-and-Hoist-09-Oct/2a1.csv` | `18Dsbq8BfugR5zBsrg9pyTa0cvm315XHq` | 2026-10-08T22:23:00Z | 1375694 | `43ad384b3176beef252e0ac4bfa09b61c2d4c904eb87ac1b89cdac573ecfbbdb` |
| `Propel-and-Hoist-09-Oct/2a1.txt` | `1wsrV7Yc2rnHAZCBl8MRAtxul2pHXYRBK` | 2026-10-08T22:23:00Z | 594 | `cbfddccb926e353bb36a61420c93ad601b178f0ee9214adfaf36bee9d44925cb` |
| `Propel-and-Hoist-09-Oct/2a10.csv` | `1dd_X3ajvI7putKE0_JbP94Y4x9t2GOuV` | 2026-10-08T22:47:52Z | 1582156 | `44a7c2b8d16cdffef7469f95572e7832ccc59deac67fa2cfa07e71f5d1795bf9` |
| `Propel-and-Hoist-09-Oct/2a10.txt` | `1tJC5-785402s8CegagPJOa4u_IdrhY5N` | 2026-10-08T22:47:52Z | 596 | `6abc8078c8bc5f0835473fe7b67da2cf22277fe08301d6f5acd9e3b9548ab33a` |
| `Propel-and-Hoist-09-Oct/2a11.csv` | `1UQESl0Lgab5Lrs9nVfcu0yFiA0IdtgH2` | 2026-10-08T22:48:30Z | 1577869 | `8e14ce55a5a86858578d96aacaa48d877c7ec9c4ef9599d7466e364ba15ef132` |
| `Propel-and-Hoist-09-Oct/2a11.txt` | `167W2hbpP3csx13dsCyi2YBOtigtiT0Qj` | 2026-10-08T22:48:30Z | 598 | `c7afad2341d3d3aeee2281dd96735ef7a627da95c0a7cf36246b69040beb25dd` |
| `Propel-and-Hoist-09-Oct/2a12.csv` | `1LgYCzjNwNdagxov9kv-5L94eDosMjRiK` | 2026-10-08T22:48:58Z | 1580312 | `c02894f91733187ebed8120b7799960c07ed5275941900c1c4ed4131b9a07bd9` |
| `Propel-and-Hoist-09-Oct/2a12.txt` | `1HIc0gOeLPYVyl9iXO7kDMA0PaETg12DC` | 2026-10-08T22:49:00Z | 598 | `a824eca357ab62a3b2ec3bd92bb65317a8b127e80114447123ffed186923d27d` |
| `Propel-and-Hoist-09-Oct/2a13.csv` | `1aBD2jo7xjeuHnQhiMCrfC5S3dNqHpgNm` | 2026-10-08T22:49:28Z | 1566800 | `d9aa560f3d0cbd5b79653ba3ef6a1e7bd72325c8bc83b423945fda8825238e24` |
| `Propel-and-Hoist-09-Oct/2a13.txt` | `1dasQhWXl7j98KY3BfMeU3YdiZ8hI_ksk` | 2026-10-08T22:49:30Z | 601 | `4db5e34232a13a9f91538f47eb9e35a8a6394ff0bc8ee622c28a1ce03ae6be9e` |
| `Propel-and-Hoist-09-Oct/2a14.csv` | `1G_obqLxg4k3cg2_n9bIOtnLjoD8v4Ljt` | 2026-10-08T22:49:58Z | 1576033 | `4a358babb7f65048f4b12ae51bb8efb7fe61c6045b32ff309578000c7684f13f` |
| `Propel-and-Hoist-09-Oct/2a14.txt` | `16cnG-HsFMldOpDn_DF9F99or1Cbhoau1` | 2026-10-08T22:49:58Z | 598 | `2c8b94c8f52ba44064da44209310828306da76589eab5f715900ccb4e1c3bada` |
| `Propel-and-Hoist-09-Oct/2a15.csv` | `1RxrT2d84x0JEctREbH1iCkCdy4nNvBFy` | 2026-10-08T22:50:28Z | 1541956 | `78a92a05e3620fa024059c1d8eb67c80d7588211b57acbbe13a07c11c4d84c46` |
| `Propel-and-Hoist-09-Oct/2a15.txt` | `1LpbeUBIWq83vGrxiw120iJ9h1x--fSOZ` | 2026-10-08T22:50:28Z | 598 | `c4b26f87ba8a592a6d7175291fd7e26092f72a103a95c09cd98561bda564fd3a` |
| `Propel-and-Hoist-09-Oct/2a16.csv` | `1hqKQK7T0nEhbtKkzIdBys8Y7VnoeZqP2` | 2026-10-08T22:50:58Z | 1580227 | `756403c47d2e169577fd7d1b8a3a9e4900f47952fe3327242f304b12f8bc0810` |
| `Propel-and-Hoist-09-Oct/2a16.txt` | `1ys8LF9xsQFVFGo-i82PfuLSH9z3aTVF2` | 2026-10-08T22:50:58Z | 601 | `5259dd25706e26bb02d908ea9a4b15091dc3bbeb650b75105c68c214e9da524c` |
| `Propel-and-Hoist-09-Oct/2a17.csv` | `1aShz3354sBSkaXP1mYMwpmAN3oaBk6Wt` | 2026-10-08T22:51:30Z | 1583928 | `e4d973b94546ca4436f98529560aaa8869f4fc11895915598a884619299279bb` |
| `Propel-and-Hoist-09-Oct/2a17.txt` | `1yFqVF0sqCSzlH9LXZN2PADFs2-KISP5y` | 2026-10-08T22:51:30Z | 601 | `a5f79377ca9d4951c122362167ed9100dc688d35448f92516d107701c8aa6582` |
| `Propel-and-Hoist-09-Oct/2a18.csv` | `1RbQF4vbl3GAEUW3y-5nFWMc9r2aVohTx` | 2026-10-08T22:52:14Z | 1578476 | `83324d40849b102e21bd98c63a400a4f12a62d133dd6556d49e3ca04ae993d09` |
| `Propel-and-Hoist-09-Oct/2a18.txt` | `1cuI8njeS7RdLneY6M1V1yewZJ4ubG7RR` | 2026-10-08T22:52:16Z | 604 | `5f8fedd96d0fe53894e642cbd1ddf769734fcd7ecf1d17c34f6612e9ea7d5271` |
| `Propel-and-Hoist-09-Oct/2a2.csv` | `1YK3EJ98MAAgWjmwAt0fdBkWy0tJEJ7lj` | 2026-10-08T22:23:32Z | 1460815 | `082b65633f3b48db2203b5374030881ea0cf7a8c130b2c0062fd2cc21159df64` |
| `Propel-and-Hoist-09-Oct/2a2.txt` | `1kmZ0cCJ7VqqAzKRPrGTSPHHnsEXQV1Lw` | 2026-10-08T22:23:32Z | 602 | `fa2d9cd6afa78a39296564299e397d3f06c11058fe78704f8cd38e0f50b35a08` |
| `Propel-and-Hoist-09-Oct/2a3.csv` | `11cRY5Qa3S7o7MYkDr9G7JZqBbriLU10w` | 2026-10-08T22:24:02Z | 1587719 | `f3872f1bccaeab782df454fe437c5accf8f90ed13583609632e60e05da659866` |
| `Propel-and-Hoist-09-Oct/2a3.txt` | `1hUIAKtEAsobBf4Up6AajTUsq4rDKnFE8` | 2026-10-08T22:24:02Z | 593 | `2f52be8bc4ce90ad2c09066981477b098cbf165426ea2519ad7e9ae188948e0d` |
| `Propel-and-Hoist-09-Oct/2a4.csv` | `1Xra7g-omMNimRrq9tuzO6pqlagfBsecT` | 2026-10-08T22:30:30Z | 1492018 | `04d5d5993bfbd394ffced733e3748b03b04f71ca9e1de44a83ced3cc748dd777` |
| `Propel-and-Hoist-09-Oct/2a4.txt` | `1PjSMfSpNurL3Q1f2v81mcIxzNcQiRK9L` | 2026-10-08T22:30:32Z | 600 | `9b7abadff21b1e4e833130a2682ab5925b3127e0846f5a967c90094b664daf45` |
| `Propel-and-Hoist-09-Oct/2a5.csv` | `1ulZShE2rDoCvO04et2JOWcz1PdebAV9o` | 2026-10-08T22:31:48Z | 1473244 | `3b776bb9bf71bba27ef282930ece9691812491aff5333b35ebb1ddbd3fad6199` |
| `Propel-and-Hoist-09-Oct/2a5.txt` | `1qIRjlmtJdWMaSUVlpBgA5EoLSbBtSxMq` | 2026-10-08T22:31:48Z | 403 | `38e509cc7418ee6278da32cfc9789136695fb64774725565bb64246f49c0a0f6` |
| `Propel-and-Hoist-09-Oct/2a6.csv` | `1ldvk0-RqAiAjvhCAk-bGtHMHeYszL8Wq` | 2026-10-08T22:32:18Z | 1531885 | `a3bc18240468e3b678da36c56f6da36eba76fdc4659b89d37c67f510f8904738` |
| `Propel-and-Hoist-09-Oct/2a6.txt` | `16P516qV03bXCwO87JjNcW6y6hFBJF68a` | 2026-10-08T22:32:18Z | 403 | `38e509cc7418ee6278da32cfc9789136695fb64774725565bb64246f49c0a0f6` |
| `Propel-and-Hoist-09-Oct/2a7.csv` | `1neculKcmmiiA0O9qc2Qm1HN4kLfoW1-g` | 2026-10-08T22:36:04Z | 1574675 | `adc48d0b0ad8ef19e531bacb1e8dd114dbfdef26fd505f9ea03392a865a70efc` |
| `Propel-and-Hoist-09-Oct/2a7.txt` | `1sg4yfgeJB1UhWJZ38jQa7NFHLZXj7C94` | 2026-10-08T22:36:04Z | 403 | `38e509cc7418ee6278da32cfc9789136695fb64774725565bb64246f49c0a0f6` |
| `Propel-and-Hoist-09-Oct/2a8.csv` | `1armOjdBu7t8XJar2G0VtM47S5iZEmdre` | 2026-10-08T22:46:36Z | 1577274 | `37a01a65d7130aa0150ffaa025d8865cdb956c276dabae1460c0021c2b456fb8` |
| `Propel-and-Hoist-09-Oct/2a8.txt` | `1iij4vcAfcsYurB9PtuTApBVKcmKBOcZQ` | 2026-10-08T22:46:36Z | 403 | `38e509cc7418ee6278da32cfc9789136695fb64774725565bb64246f49c0a0f6` |
| `Propel-and-Hoist-09-Oct/2a9.csv` | `1_4CAKRt8vq72xSpg1GJW9S-hU9fTzDpg` | 2026-10-08T22:47:18Z | 1580164 | `e319a0ff7880816dddb76215b278b0b953f49be91c9ef52e2ace6a072b36a190` |
| `Propel-and-Hoist-09-Oct/2a9.txt` | `1a9LRTOs2fl6kt-7J6w-Gkc3hHJm_OF-7` | 2026-10-08T22:47:18Z | 403 | `38e509cc7418ee6278da32cfc9789136695fb64774725565bb64246f49c0a0f6` |
| `Swing-08-Oct/scope_40.txt` | `1uiGZnD-xv87L5PmdHO7oYP5pJMVewUNM` | 2026-10-07T23:10:00Z | 609 | `9cad426d9f0a396af1b031299b7210d14877b1aee9470a5dbeef6c1da7459788` |
| `Swing-08-Oct/scope_45.csv` | `1JAI0allrldycAH-VHZEsxR_NZUpZTYeC` | 2026-10-07T23:13:20Z | 1583201 | `c12bc77e7d457408dfbf644e7759974e9f440f3854a5c33b95b253cb63fb3b66` |
| `Swing-08-Oct/scope_46.csv` | `1bakVf4OgkS4Vo5B2MgJK7k7TtmfsNguw` | 2026-10-07T23:14:00Z | 1584749 | `f4f934cd0038ab20b5af17b44a086ff72a386ebaf58681572210144f20811e30` |
| `Swing-08-Oct/scope_50.csv` | `185NdG4armMenP1vXsQNo8hs21aCTkTEs` | 2026-10-07T23:16:48Z | 1579541 | `f1722d752ef818af8cc2189f7adeb3e9d586c10e1e406fb741737ad712ea4457` |
| `Swing-08-Oct/scope_50.txt` | `1Q4EfLqXT1Zn9Gmu0k5Q-IUxyDd0tnaGf` | 2026-10-07T23:16:48Z | 607 | `0ace59695e67adc4cdbdec4d0c19e9c0b01b0f40706df37e553cda68dce1d773` |
| `Swing-08-Oct/scope_55.txt` | `1uweEwYcRSPK_omWDhPReSWXS3Tm6AE7r` | 2026-10-07T23:19:46Z | 607 | `b5c6708f379c0917066535a3af82be3d931449abf7d2240dbe5c8edf016e6f11` |
| `Swing-08-Oct/scope_59.csv` | `1yWEhVV6l5p4pADLRi0q1e_QQ2h8IaMi8` | 2026-10-07T23:22:24Z | 1583115 | `133b00418d9792fcd56a4aaa2e3e305198c516e6d1895a3a8a41785abe28270f` |
| `Swing-08-Oct/scope_60.txt` | `10nll_IdqWqMN4I8_ncUe9CZb3UTEB23f` | 2026-10-07T23:23:10Z | 605 | `ab08a6bb0d23acdf872b7e517e905e3d95b9b7df05c91f017c513f23d38051fa` |
| `Swing-08-Oct/scope_61.csv` | `1KmNH1YAnWCgrYND2lASoSVggLp1-pX6q` | 2026-10-07T23:23:46Z | 1581043 | `26c332bf15b0a808c82586dda023dc883618ed0ede6116e15e24e72146c51024` |
| `Swing-08-Oct/scope_64.csv` | `1GE0LNzY0tjXRHloqefNvx3-lOf4WG5eh` | 2026-10-07T23:29:04Z | 1588719 | `622e36bb46d9fbb6d35119016e7accd79b419a97e545e67222d05bfa7c412e46` |
| `Swing-08-Oct/scope_66.csv` | `1YkgnsC7mC4bPv0Z5dgBc_-F2xKVX_uAG` | 2026-10-07T23:37:44Z | 1420831 | `fd295773ecaf18eb26f5026579c5064a626645143948a2baf5f335da90c3eea2` |
| `Swing-08-Oct/scope_66.txt` | `1j8GbXHfz5pVBoc7yJEnkyrN2ocXJjvKQ` | 2026-10-07T23:37:44Z | 594 | `ff1acbb101419978074d613900e0e30e3bd345ccbd6a1fceb677abb293df87dc` |
