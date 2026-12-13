// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

uint256 constant EDGE_CHAIN_ID = 5757;
address constant INDEX = address(0x67);

// Both prepaid Pali pairs are synthetic batch 1 on separate histories.
// Suffixes identify native units per gas. The sequencer default is 100.
bytes32 constant RECURSION = 0x55d730000f79c76d92264416171db191e65dc60c08a965710a2a33398937b227;
bytes32 constant BATCH_100 = 0x101e85d455cb4d4dcc17669e463d6db98492b7025e53d6656c0db6357a38f3dd;
bytes32 constant RECEIPT_100 = 0xb105800cddebf0f9c1b0b128ff9bcd19d9e8eb6d602a5e978330a52fdafeafa3;
bytes32 constant PREV_100 = 0x0fe22df13b1d2aa5425d5e7d512934c84e24703b24a4b303d6924cd7391352ea;
bytes32 constant NEXT_100 = 0x7b0a79bee4615c29428e61abb0f23ca5ed2add2df4a1d58f4b1246b4d668c52e;
bytes32 constant OUTPUT_100 = 0x312a4e6fdc556d7e49da86253dbfc77b372d81e69cbb49b203ec4c0d0849d9cf;

// The earlier lab build used the same statement but a different recursion profile.
bytes32 constant LAB_RECURSION = 0x5ace03868fa9c5fc2f10a9a8fa99eb89202672713e086053d6861d9539ea2009;
bytes32 constant LAB_RECEIPT_100 = 0xc038ab1fa55dc233c0b1a83e5ebc50d300c919290298b7e5b4efdbea848e2a90;
bytes32 constant BATCH_1000 = 0x62396b22a242548736eb54c0d5d9f9501852dfa6381ed73d9aedc6e9dce882b3;
bytes32 constant RECEIPT_1000 = 0x69205f39caff45e2bf9a0df83d998672b45d305c2520490a0443e794119cce75;
bytes32 constant PREV_1000 = 0x7f7340afb818528975bc1e8a5ff5aae7f6a8dea1254922557b647876477d86ab;
bytes32 constant NEXT_1000 = 0x1cf922c57149e617f7508162c0204fd5ab1951776912002733f8cf41fd6c77ea;
bytes32 constant OUTPUT_1000 = 0x7c573fcd58a550352076af7afe50e7e4c49f3f1f159ac5673a644f9f43885387;

bytes32 constant LOGS_ROOT = 0xd76f53da6c180dc0ddc4a301011e8ed1dc3fad1b023044999dabbd3fd6038a11;
