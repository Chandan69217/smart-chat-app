import { Router } from 'express';
import { prisma } from '../lib/prisma';
import { requireAuth, AuthRequest } from '../middleware/auth';
import { validate } from '../middleware/validate';
import { idParamSchema } from '../validators/contacts.validators';

export const channelsRouter = Router();
channelsRouter.use(requireAuth);

channelsRouter.get('/', async (req: AuthRequest, res, next) => {
  try {
    const userId = req.userId!;
    const channels = await prisma.channel.findMany({
      include: { follows: { where: { userId } } },
      orderBy: { name: 'asc' },
    });
    res.json({
      success: true,
      channels: channels.map((c) => ({
        id: c.id,
        slug: c.slug,
        name: c.name,
        category: c.category,
        followersLabel: c.followersLabel,
        latestPost: c.latestPost,
        isVerified: c.isVerified,
        isFollowing: c.follows.length > 0,
      })),
    });
  } catch (err) {
    next(err);
  }
});

channelsRouter.post(
  '/:id/follow',
  validate({ params: idParamSchema }),
  async (req: AuthRequest, res, next) => {
    try {
      const userId = req.userId!;
      const channelId = String(req.params.id);
      const existing = await prisma.channelFollow.findUnique({
        where: { userId_channelId: { userId, channelId } },
      });
      if (existing) {
        await prisma.channelFollow.delete({ where: { id: existing.id } });
        res.json({ success: true, isFollowing: false });
      } else {
        await prisma.channelFollow.create({ data: { userId, channelId } });
        res.json({ success: true, isFollowing: true });
      }
    } catch (err) {
      next(err);
    }
  },
);
