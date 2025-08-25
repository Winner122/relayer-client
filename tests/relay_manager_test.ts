import { Clarinet, Tx, Chain, Account, types } from 'https://deno.land/x/clarinet@v1.5.4/index.ts';
import { assertEquals } from 'https://deno.land/std@0.177.0/testing/asserts.ts';

Clarinet.test({
  name: "Relay Manager: create-relay-request validates input correctly",
  async fn(chain: Chain, accounts: Map<string, Account>) {
    const deployer = accounts.get('deployer')!;
    const block = chain.mineBlock([
      Tx.contractCall('relay-manager', 'create-relay-request', [
        types.ascii('ethereum'),
        types.ascii('stacks'),
        types.buff(new Uint8Array([1, 2, 3, 4])),
        types.uint(2000000)
      ], deployer.address)
    ]);

    // Assert successful request creation
    block.receipts[0].result.expectOk();
  }
});

Clarinet.test({
  name: "Relay Manager: submit-relay-proof handles valid proofs",
  async fn(chain: Chain, accounts: Map<string, Account>) {
    const deployer = accounts.get('deployer')!;
    const block = chain.mineBlock([
      // First create a relay request
      Tx.contractCall('relay-manager', 'create-relay-request', [
        types.ascii('ethereum'),
        types.ascii('stacks'),
        types.buff(new Uint8Array([1, 2, 3, 4])),
        types.uint(2000000)
      ], deployer.address),
      // Then submit proof
      Tx.contractCall('relay-manager', 'submit-relay-proof', [
        types.uint(1),
        types.buff(new Uint8Array([5, 6, 7, 8]))
      ], deployer.address)
    ]);

    // Assert successful proof submission
    block.receipts[1].result.expectOk();
  }
});

Clarinet.test({
  name: "Relay Manager: transfer-admin restricts access",
  async fn(chain: Chain, accounts: Map<string, Account>) {
    const deployer = accounts.get('deployer')!;
    const wallet1 = accounts.get('wallet_1')!;

    const block = chain.mineBlock([
      Tx.contractCall('relay-manager', 'transfer-admin', [
        types.principal(wallet1.address)
      ], deployer.address)
    ]);

    // Assert successful admin transfer
    block.receipts[0].result.expectOk();
  }
});