// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

uint256 constant EDGE_CHAIN_ID = 5757;
address constant INDEX = address(0x67);

// Both priced cases start from the same synthetic batch zero.
// The base fee buys 100 native units per gas. The two tips are 7 and 0.
bytes32 constant RECURSION = 0x923addb7af69f5d66778eab877c1166f9d1207915e9c859bcb4a5852a7b11d68;
bytes32 constant BATCH_100 = 0x5aa3b6bfdee8f8bef4ed78a37f3ab8be0488c94f62ca642fb146374641545c38;
bytes32 constant RECEIPT_100 = 0x26d6a0f4054c8048a504702098b1096e1b9b533e521f699df2c3a087a4e430a5;
bytes32 constant PREV_100 = 0x9c721420e6851cfbb8582cb133640fab1eaea875a7d4b0d8f5154bd4640c011f;
bytes32 constant NEXT_100 = 0xeaabcd126126bd1a1b0bf238c8074c37e4455cc8a191330ccf97fe9b4ee4d6f2;
bytes32 constant OUTPUT_100 = 0x90662b826fe281292bc37558910c967caceffa40a41c9adb3d74f8fd085fe948;

bytes32 constant RECEIPT_ZERO_TIP = 0xbf2c8dca18480be56690365e9fb8b8f8b3a24a3bb3f874fa7738b6d998956651;
bytes32 constant NEXT_ZERO_TIP = 0xd5f70c4e45772d53c11dd7380a2a6792f97711617f4f216df73dc9de8280bdee;
bytes32 constant OUTPUT_ZERO_TIP = 0x11c8163b8e3dd416292ad09348f78caf39649295ca590d5b7e42f8b8298bd984;

// Model the tipped statement under a different profile. Keep the lab 1,000-unit vector.
bytes32 constant LAB_RECURSION = 0x5ace03868fa9c5fc2f10a9a8fa99eb89202672713e086053d6861d9539ea2009;
bytes32 constant LAB_RECEIPT_100 = 0xee1ce61f732fbb98f85da1f0c731e2771e49f6ad779549305768497b3005a2d0;
bytes32 constant BATCH_1000 = 0x62396b22a242548736eb54c0d5d9f9501852dfa6381ed73d9aedc6e9dce882b3;
bytes32 constant RECEIPT_1000 = 0x69205f39caff45e2bf9a0df83d998672b45d305c2520490a0443e794119cce75;
bytes32 constant PREV_1000 = 0x7f7340afb818528975bc1e8a5ff5aae7f6a8dea1254922557b647876477d86ab;
bytes32 constant NEXT_1000 = 0x1cf922c57149e617f7508162c0204fd5ab1951776912002733f8cf41fd6c77ea;
bytes32 constant OUTPUT_1000 = 0x7c573fcd58a550352076af7afe50e7e4c49f3f1f159ac5673a644f9f43885387;

bytes32 constant LOGS_ROOT = 0xd76f53da6c180dc0ddc4a301011e8ed1dc3fad1b023044999dabbd3fd6038a11;
