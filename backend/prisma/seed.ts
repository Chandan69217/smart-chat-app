import { PrismaClient, MessageType, DeliveryStatus, CallDirection, PresenceStatus } from '@prisma/client';

const prisma = new PrismaClient();

async function main() {
  console.log('Seeding Candy Messenger MySQL database...');

  // 1. Seed primary demo user (+12345677890)
  const me = await prisma.user.upsert({
    where: { phone: '+12345677890' },
    update: {},
    create: {
      phone: '+12345677890',
      name: 'Alexander Thorne',
      bio: 'Creative Director at Nexus. Building joyful digital experiences.',
      status: PresenceStatus.ONLINE,
      avatarUrl: 'assets/images/alexander_thorne.png',
    },
  });

  // 2. Seed contacts/users
  const contactSpecs = [
    { phone: '+14155550199', name: 'Sarah Chen', bio: 'Design Lead • Prototyping', avatarUrl: 'assets/images/sarah_chen.png', status: PresenceStatus.ONLINE, pinned: true },
    { phone: '+14155550181', name: 'Julianne Moore', bio: 'UI/UX Architect @ Candy', avatarUrl: 'assets/images/julianne_moore.png', status: PresenceStatus.ONLINE, pinned: true },
    { phone: '+14155550183', name: 'Marcus Holloway', bio: 'Shipping something cool 🚀', avatarUrl: 'assets/images/marcus_holloway.png', status: PresenceStatus.AWAY, pinned: false },
    { phone: '+14155550182', name: 'Lila Vance', bio: 'Reading & design systems.', avatarUrl: 'assets/images/lila_vance.png', status: PresenceStatus.OFFLINE, pinned: false },
    { phone: '+14155550142', name: 'Alice Wonder', bio: 'Creating joyful moments ✨', avatarUrl: 'assets/images/alice.png', status: PresenceStatus.ONLINE, pinned: true },
    { phone: '+14155550188', name: 'Ben Carter', bio: 'Coffee, code & good playlists.', avatarUrl: 'assets/images/ben.png', status: PresenceStatus.AWAY, pinned: false },
    { phone: '+14155550194', name: 'Chloe Bennett', bio: 'Photographer & dreamer 📷', avatarUrl: 'assets/images/chloe.png', status: PresenceStatus.ONLINE, pinned: false },
  ];

  const usersByName: Record<string, typeof me> = {};
  for (const spec of contactSpecs) {
    const u = await prisma.user.upsert({
      where: { phone: spec.phone },
      update: {},
      create: {
        phone: spec.phone,
        name: spec.name,
        bio: spec.bio,
        avatarUrl: spec.avatarUrl,
        status: spec.status,
      },
    });
    usersByName[spec.name] = u;

    await prisma.contact.upsert({
      where: { ownerId_phone: { ownerId: me.id, phone: spec.phone } },
      update: {},
      create: {
        ownerId: me.id,
        targetUserId: u.id,
        name: spec.name,
        phone: spec.phone,
        about: spec.bio,
        avatarUrl: spec.avatarUrl,
        isPinned: spec.pinned,
      },
    });
  }

  // 3. Seed 1-on-1 chat with Sarah Chen (with Event & Starred message)
  const existingThreads = await prisma.chatThread.count();
  if (existingThreads === 0) {
    const sarah = usersByName['Sarah Chen'];
    const julianne = usersByName['Julianne Moore'];
    const marcus = usersByName['Marcus Holloway'];

    const sarahThread = await prisma.chatThread.create({
      data: {
        isGroup: false,
        participants: {
          create: [
            { userId: me.id, isPinned: true, unreadCount: 1 },
            { userId: sarah.id },
          ],
        },
      },
    });

    await prisma.chatMessage.create({
      data: {
        threadId: sarahThread.id,
        senderId: sarah.id,
        type: MessageType.TEXT,
        text: 'Hey! The Candy backend with Prisma & MySQL is live! 🚀',
        deliveryStatus: DeliveryStatus.READ,
      },
    });

    const starredMsg = await prisma.chatMessage.create({
      data: {
        threadId: sarahThread.id,
        senderId: sarah.id,
        type: MessageType.TEXT,
        text: "Let's review the final prototype today at 2 PM!",
        deliveryStatus: DeliveryStatus.READ,
      },
    });

    await prisma.starredMessage.create({
      data: { userId: me.id, messageId: starredMsg.id },
    });

    await prisma.chatMessage.create({
      data: {
        threadId: sarahThread.id,
        senderId: sarah.id,
        type: MessageType.EVENT,
        text: '',
        eventData: {
          title: 'Prototype Review',
          dateLabel: 'Today · 2:00 PM',
          location: 'Design Studio / Call Link',
          goingCount: 4,
          rsvps: { [me.id]: 'going' },
        },
      },
    });

    // 4. Seed Group Chat: Design Squad (with interactive Poll & Document)
    const groupThread = await prisma.chatThread.create({
      data: {
        isGroup: true,
        name: 'Design Squad',
        initials: 'DS',
        participants: {
          create: [
            { userId: me.id, role: 'ADMIN', isPinned: true },
            { userId: sarah.id },
            { userId: julianne.id },
            { userId: marcus.id },
          ],
        },
      },
    });

    await prisma.chatMessage.create({
      data: {
        threadId: groupThread.id,
        senderId: julianne.id,
        type: MessageType.DOCUMENT,
        text: 'Updated spec document attached for handoff.',
        documentName: 'Candy_UI_Spec_v2.pdf',
        documentSize: '2.4 MB',
        documentExt: 'PDF',
      },
    });

    await prisma.chatMessage.create({
      data: {
        threadId: groupThread.id,
        senderId: sarah.id,
        type: MessageType.POLL,
        text: '',
        pollData: {
          question: 'Which accent should we ship as default?',
          allowMultiple: false,
          options: [
            { id: 'o1', label: 'Neon Pink 💖', voterIds: [me.id, sarah.id] },
            { id: 'o2', label: 'Sky Breeze 🩵', voterIds: [julianne.id] },
            { id: 'o3', label: 'Magic Violet 💜', voterIds: [marcus.id] },
          ],
        },
      },
    });

    // 5. Seed Call History
    await prisma.callRecord.createMany({
      data: [
        {
          callerId: sarah.id,
          calleeId: me.id,
          contactName: sarah.name,
          avatarUrl: sarah.avatarUrl,
          isVideo: true,
          direction: CallDirection.INCOMING,
          durationLabel: '14:22',
        },
        {
          callerId: me.id,
          calleeId: julianne.id,
          contactName: julianne.name,
          avatarUrl: julianne.avatarUrl,
          isVideo: false,
          direction: CallDirection.OUTGOING,
          durationLabel: '06:08',
        },
        {
          callerId: marcus.id,
          calleeId: me.id,
          contactName: marcus.name,
          avatarUrl: marcus.avatarUrl,
          isVideo: false,
          direction: CallDirection.MISSED,
        },
      ],
    });

    // 6. Seed 24h Status Updates
    const expires = new Date(Date.now() + 24 * 60 * 60 * 1000);
    await prisma.statusUpdate.createMany({
      data: [
        {
          userId: sarah.id,
          imageUrl: 'assets/images/media_workspace.png',
          caption: 'Morning coffee & fresh Candy prototypes ☕✨',
          expiresAt: expires,
        },
        {
          userId: julianne.id,
          text: 'Shipping our biggest release today! 🚀💖',
          bgStartHex: '#E040A0',
          bgEndHex: '#7C52AA',
          expiresAt: expires,
        },
      ],
    });

    // 7. Seed Linked Device
    await prisma.linkedDevice.create({
      data: {
        userId: me.id,
        name: 'Chrome on Windows',
        platform: 'Web',
      },
    });
  }

  // 8. Seed Channels
  const channelSpecs = [
    { slug: 'flutter-updates', name: 'Flutter Updates', category: 'Tech', followersLabel: '4.2M followers', latestPost: 'Flutter 3.41 ships smoother Impeller rendering!' },
    { slug: 'candy-design', name: 'Candy Design Hub', category: 'Design', followersLabel: '860K followers', latestPost: 'New dark velvet palettes are live ✨' },
    { slug: 'tech-pulse', name: 'Tech Pulse Daily', category: 'News', followersLabel: '2.1M followers', latestPost: 'Top 5 mobile UI trends for 2027.' },
  ];
  for (const spec of channelSpecs) {
    const ch = await prisma.channel.upsert({
      where: { slug: spec.slug },
      update: {},
      create: spec,
    });
    if (spec.slug === 'candy-design') {
      await prisma.channelFollow.upsert({
        where: { userId_channelId: { userId: me.id, channelId: ch.id } },
        update: {},
        create: { userId: me.id, channelId: ch.id },
      });
    }
  }

  console.log('Seed completed! Demo login phone: +12345677890');
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
