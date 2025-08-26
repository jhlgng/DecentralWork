import { describe, it, expect, beforeEach } from "vitest";

interface Job {
  client: string;
  description: string;
  budget: bigint;
  deadline: bigint;
  status: bigint;
  acceptedBidder?: string;
  acceptedBidAmount?: bigint;
  acceptedTimeline?: bigint;
}

interface Bid {
  bidAmount: bigint;
  timeline: bigint;
  message: string;
}

const mockContract = {
  admin: "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM" as string,
  paused: false as boolean,
  nextJobId: 1n as bigint,
  jobCount: 0n as bigint,
  jobs: new Map<bigint, Job>(),
  bids: new Map<string, Bid>(), // Key as `${jobId}-${bidder}`
  jobBidCount: new Map<bigint, bigint>(),

  isAdmin(caller: string): boolean {
    return caller === this.admin;
  },

  setPaused(caller: string, pause: boolean): { value: boolean } | { error: number } {
    if (!this.isAdmin(caller)) return { error: 100 };
    this.paused = pause;
    return { value: pause };
  },

  postJob(caller: string, description: string, budget: bigint, deadline: bigint): { value: bigint } | { error: number } {
    if (this.paused) return { error: 110 };
    if (description.length === 0) return { error: 112 };
    if (budget <= 0n) return { error: 104 };
    if (deadline <= 0n) return { error: 105 }; // Simplified, assume block-height >0
    const jobId = this.nextJobId;
    if (this.jobs.has(jobId)) return { error: 102 };
    this.jobs.set(jobId, {
      client: caller,
      description,
      budget,
      deadline,
      status: 0n,
    });
    this.jobBidCount.set(jobId, 0n);
    this.nextJobId += 1n;
    this.jobCount += 1n;
    return { value: jobId };
  },

  placeBid(caller: string, jobId: bigint, bidAmount: bigint, timeline: bigint, message: string): { value: boolean } | { error: number } {
    if (this.paused) return { error: 110 };
    if (!this.jobs.has(jobId)) return { error: 103 };
    const job = this.jobs.get(jobId)!;
    if (job.status !== 0n) return { error: 108 };
    if (bidAmount <= 0n) return { error: 104 };
    if (timeline <= 0n) return { error: 113 };
    const bidKey = `${jobId.toString()}-${caller}`;
    if (this.bids.has(bidKey)) return { error: 106 };
    this.bids.set(bidKey, { bidAmount, timeline, message });
    this.jobBidCount.set(jobId, (this.jobBidCount.get(jobId) || 0n) + 1n);
    return { value: true };
  },

  acceptBid(caller: string, jobId: bigint, bidder: string): { value: boolean } | { error: number } {
    if (this.paused) return { error: 110 };
    if (!this.jobs.has(jobId)) return { error: 103 };
    const job = this.jobs.get(jobId)!;
    if (job.client !== caller) return { error: 107 };
    if (job.status !== 0n) return { error: 108 };
    const bidKey = `${jobId.toString()}-${bidder}`;
    const bid = this.bids.get(bidKey);
    if (!bid) return { error: 114 };
    job.status = 1n;
    job.acceptedBidder = bidder;
    job.acceptedBidAmount = bid.bidAmount;
    job.acceptedTimeline = bid.timeline;
    this.jobs.set(jobId, job);
    return { value: true };
  },

  updateStatus(caller: string, jobId: bigint, newStatus: bigint): { value: boolean } | { error: number } {
    if (this.paused) return { error: 110 };
    if (!this.jobs.has(jobId)) return { error: 103 };
    const job = this.jobs.get(jobId)!;
    if (![2n, 3n].includes(newStatus)) return { error: 109 };
    const isClient = job.client === caller;
    const isBidder = job.acceptedBidder === caller;
    if (newStatus === 3n) {
      if (!isClient && !isBidder) return { error: 100 };
    } else {
      if (!isBidder) return { error: 100 };
    }
    if (job.status === newStatus) return { error: 109 };
    job.status = newStatus;
    this.jobs.set(jobId, job);
    return { value: true };
  },
};

describe("DecentralWork Job Marketplace", () => {
  beforeEach(() => {
    mockContract.admin = "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM";
    mockContract.paused = false;
    mockContract.nextJobId = 1n;
    mockContract.jobCount = 0n;
    mockContract.jobs = new Map();
    mockContract.bids = new Map();
    mockContract.jobBidCount = new Map();
  });

  it("should post a job when called by user", () => {
    const result = mockContract.postJob("ST2CY5...", "Build website", 1000n, 10000n);
    expect(result).toEqual({ value: 1n });
    expect(mockContract.jobs.get(1n)?.client).toBe("ST2CY5...");
    expect(mockContract.jobCount).toBe(1n);
  });

  it("should prevent posting job with invalid budget", () => {
    const result = mockContract.postJob("ST2CY5...", "Build website", 0n, 10000n);
    expect(result).toEqual({ error: 104 });
  });

  it("should place a bid on a job", () => {
    mockContract.postJob("ST2CY5...", "Build website", 1000n, 10000n);
    const result = mockContract.placeBid("ST3NB...", 1n, 800n, 5000n, "I can do it");
    expect(result).toEqual({ value: true });
    expect(mockContract.bids.get("1-ST3NB...")?.bidAmount).toBe(800n);
    expect(mockContract.jobBidCount.get(1n)).toBe(1n);
  });

  it("should prevent bidding on non-open job", () => {
    mockContract.postJob("ST2CY5...", "Build website", 1000n, 10000n);
    mockContract.placeBid("ST3NB...", 1n, 800n, 5000n, "I can do it");
    mockContract.acceptBid("ST2CY5...", 1n, "ST3NB...");
    const result = mockContract.placeBid("ST4PFH...", 1n, 700n, 4000n, "Better offer");
    expect(result).toEqual({ error: 108 });
  });

  it("should accept a bid by client", () => {
    mockContract.postJob("ST2CY5...", "Build website", 1000n, 10000n);
    mockContract.placeBid("ST3NB...", 1n, 800n, 5000n, "I can do it");
    const result = mockContract.acceptBid("ST2CY5...", 1n, "ST3NB...");
    expect(result).toEqual({ value: true });
    expect(mockContract.jobs.get(1n)?.status).toBe(1n);
    expect(mockContract.jobs.get(1n)?.acceptedBidder).toBe("ST3NB...");
  });

  it("should prevent non-client from accepting bid", () => {
    mockContract.postJob("ST2CY5...", "Build website", 1000n, 10000n);
    mockContract.placeBid("ST3NB...", 1n, 800n, 5000n, "I can do it");
    const result = mockContract.acceptBid("ST4PFH...", 1n, "ST3NB...");
    expect(result).toEqual({ error: 107 });
  });

  it("should update status to completed by bidder", () => {
    mockContract.postJob("ST2CY5...", "Build website", 1000n, 10000n);
    mockContract.placeBid("ST3NB...", 1n, 800n, 5000n, "I can do it");
    mockContract.acceptBid("ST2CY5...", 1n, "ST3NB...");
    const result = mockContract.updateStatus("ST3NB...", 1n, 2n);
    expect(result).toEqual({ value: true });
    expect(mockContract.jobs.get(1n)?.status).toBe(2n);
  });

  it("should update status to cancelled by client", () => {
    mockContract.postJob("ST2CY5...", "Build website", 1000n, 10000n);
    mockContract.placeBid("ST3NB...", 1n, 800n, 5000n, "I can do it");
    mockContract.acceptBid("ST2CY5...", 1n, "ST3NB...");
    const result = mockContract.updateStatus("ST2CY5...", 1n, 3n);
    expect(result).toEqual({ value: true });
    expect(mockContract.jobs.get(1n)?.status).toBe(3n);
  });

  it("should not allow unauthorized status update", () => {
    mockContract.postJob("ST2CY5...", "Build website", 1000n, 10000n);
    mockContract.placeBid("ST3NB...", 1n, 800n, 5000n, "I can do it");
    mockContract.acceptBid("ST2CY5...", 1n, "ST3NB...");
    const result = mockContract.updateStatus("ST4PFH...", 1n, 2n);
    expect(result).toEqual({ error: 100 });
  });

  it("should not allow operations when paused", () => {
    mockContract.setPaused(mockContract.admin, true);
    const postResult = mockContract.postJob("ST2CY5...", "Build website", 1000n, 10000n);
    expect(postResult).toEqual({ error: 110 });
  });
});