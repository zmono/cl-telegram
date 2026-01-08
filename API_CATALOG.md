# Telegram API Catalog

This document catalogs all available Telegram APIs, scraped from [core.telegram.org](https://core.telegram.org/).

---

## API Overview

Telegram offers **three main APIs** for developers:

| API | Purpose | Protocol | Auth Method |
|-----|---------|----------|-------------|
| **Bot API** | Create bots with HTTPS interface | HTTP/JSON | Bot Token |
| **TDLib** | Build full Telegram clients | MTProto (wrapped) | Phone + 2FA |
| **Gateway API** | Send verification codes (SMS replacement) | HTTP/JSON | Business Account |

---

## Bot API

The Bot API is the primary target for this library. It's an HTTP-based interface for building bots.

- **Base URL**: `https://api.telegram.org/bot<token>/`
- **Methods**: GET or POST
- **Content Types**: `application/json`, `application/x-www-form-urlencoded`, `multipart/form-data`
- **Updates**: Long polling (`getUpdates`) or Webhooks (`setWebhook`)

### Getting Updates

| Method | Description |
|--------|-------------|
| `getUpdates` | Long polling for incoming updates |
| `setWebhook` | Register webhook URL for push updates |
| `deleteWebhook` | Remove webhook integration |
| `getWebhookInfo` | Get current webhook status |

**Update Types** (fields in `Update` object):
- `message` - New incoming message
- `edited_message` - Edited message
- `channel_post` - New channel post
- `edited_channel_post` - Edited channel post
- `business_connection` - Business connection update
- `business_message` - Message from connected business
- `message_reaction` - Reaction to a message
- `message_reaction_count` - Aggregated reaction count
- `inline_query` - Incoming inline query
- `chosen_inline_result` - Inline result chosen by user
- `callback_query` - Callback from inline keyboard
- `shipping_query` - Shipping address query (payments)
- `pre_checkout_query` - Pre-checkout confirmation (payments)
- `paid_media_purchased` - Paid media purchase
- `poll` - Poll state changed
- `poll_answer` - User changed poll vote
- `my_chat_member` - Bot's chat member status changed
- `chat_member` - Chat member status changed
- `chat_join_request` - User requested to join chat
- `chat_boost` - Chat was boosted
- `removed_chat_boost` - Boost was removed

---

### Available Types

#### Core Entities

| Type | Description |
|------|-------------|
| `User` | Telegram user or bot |
| `Chat` | Chat (private, group, supergroup, channel) |
| `ChatFullInfo` | Full chat information |
| `Message` | A message in any chat |
| `MessageId` | Unique message identifier |
| `MessageEntity` | Special entity in text (mention, URL, bold, etc.) |
| `MessageOrigin` | Origin of a forwarded message |

#### Media Types

| Type | Description |
|------|-------------|
| `PhotoSize` | Photo or thumbnail size variant |
| `Animation` | GIF or H.264/MPEG-4 animation |
| `Audio` | Audio file (music) |
| `Document` | General file |
| `Video` | Video file |
| `VideoNote` | Round video message |
| `Voice` | Voice message (.ogg OPUS) |
| `Sticker` | Sticker (WEBP, TGS, WEBM) |
| `StickerSet` | Collection of stickers |
| `Story` | Telegram Story |
| `Contact` | Phone contact |
| `Dice` | Animated dice/emoji |
| `Poll` | Native poll |
| `PollOption` | Single poll option |
| `PollAnswer` | User's poll vote |
| `Location` | Geographic location |
| `Venue` | Venue with location |
| `Game` | HTML5 game |

#### Paid Media

| Type | Description |
|------|-------------|
| `PaidMediaInfo` | Paid media information |
| `PaidMediaPurchased` | Paid media purchase event |

#### Keyboards

| Type | Description |
|------|-------------|
| `ReplyKeyboardMarkup` | Custom reply keyboard |
| `KeyboardButton` | Button in reply keyboard |
| `ReplyKeyboardRemove` | Remove reply keyboard |
| `InlineKeyboardMarkup` | Inline keyboard attached to message |
| `InlineKeyboardButton` | Button in inline keyboard |
| `ForceReply` | Force user to reply |
| `LoginUrl` | Telegram Login button |
| `CallbackQuery` | Callback from inline button |
| `CallbackGame` | Game callback placeholder |

#### Chat Management

| Type | Description |
|------|-------------|
| `ChatPhoto` | Chat profile photo |
| `ChatInviteLink` | Invite link for chat |
| `ChatMember` | Chat member info |
| `ChatMemberOwner` | Chat owner |
| `ChatMemberAdministrator` | Chat administrator |
| `ChatMemberMember` | Regular member |
| `ChatMemberRestricted` | Restricted member |
| `ChatMemberLeft` | Member who left |
| `ChatMemberBanned` | Banned member |
| `ChatMemberUpdated` | Member status change |
| `ChatJoinRequest` | User join request |
| `ChatPermissions` | Chat permissions |
| `ChatLocation` | Location-based chat info |

#### Forum Topics

| Type | Description |
|------|-------------|
| `ForumTopic` | Forum topic |
| `ForumTopicCreated` | Topic created service message |
| `ForumTopicEdited` | Topic edited service message |
| `ForumTopicClosed` | Topic closed service message |
| `ForumTopicReopened` | Topic reopened service message |
| `GeneralForumTopicHidden` | General topic hidden |
| `GeneralForumTopicUnhidden` | General topic unhidden |

#### Boosts & Giveaways

| Type | Description |
|------|-------------|
| `ChatBoost` | Chat boost info |
| `ChatBoostSource` | Boost source (premium/gift/giveaway) |
| `ChatBoostUpdated` | Boost added/changed |
| `ChatBoostRemoved` | Boost removed |
| `Giveaway` | Giveaway parameters |
| `GiveawayWinners` | Giveaway winners |
| `GiveawayCompleted` | Giveaway finished |
| `GiveawayCreated` | Giveaway created service message |

#### Bot Settings

| Type | Description |
|------|-------------|
| `BotCommand` | Bot command |
| `BotCommandScope` | Command visibility scope |
| `BotName` | Bot's name |
| `BotDescription` | Bot's description |
| `BotShortDescription` | Bot's short description |
| `MenuButton` | Menu button in private chat |

#### Reactions

| Type | Description |
|------|-------------|
| `ReactionType` | Reaction type (emoji or custom) |
| `ReactionTypeEmoji` | Standard emoji reaction |
| `ReactionTypeCustomEmoji` | Custom emoji reaction |
| `MessageReactionUpdated` | Reaction change on message |
| `MessageReactionCountUpdated` | Aggregated reaction counts |

#### Business Features

| Type | Description |
|------|-------------|
| `BusinessConnection` | Business account connection |
| `BusinessMessagesDeleted` | Messages deleted in business chat |
| `BusinessIntro` | Business account intro |
| `BusinessLocation` | Business location |
| `BusinessOpeningHours` | Business hours |

#### Gifts

| Type | Description |
|------|-------------|
| `Gift` | Gift information |
| `GiftInfo` | Gift attached to message |
| `UniqueGift` | Unique/upgraded gift |
| `UniqueGiftInfo` | Unique gift details |
| `AcceptedGiftTypes` | Accepted gift types settings |

---

### Available Methods

#### Basic

| Method | Description |
|--------|-------------|
| `getMe` | Get bot info |
| `logOut` | Log out from cloud Bot API |
| `close` | Close bot instance |

#### Messages

| Method | Description |
|--------|-------------|
| `sendMessage` | Send text message |
| `forwardMessage` | Forward message |
| `forwardMessages` | Forward multiple messages |
| `copyMessage` | Copy message without forward tag |
| `copyMessages` | Copy multiple messages |
| `deleteMessage` | Delete message |
| `deleteMessages` | Delete multiple messages |

#### Media

| Method | Description |
|--------|-------------|
| `sendPhoto` | Send photo |
| `sendAudio` | Send audio file |
| `sendDocument` | Send general file |
| `sendVideo` | Send video |
| `sendAnimation` | Send animation (GIF) |
| `sendVoice` | Send voice message |
| `sendVideoNote` | Send round video note |
| `sendPaidMedia` | Send paid media content |
| `sendMediaGroup` | Send album of photos/videos |
| `sendLocation` | Send location |
| `sendVenue` | Send venue |
| `sendContact` | Send phone contact |
| `sendPoll` | Send native poll |
| `sendDice` | Send animated emoji |
| `sendChecklist` | Send checklist |
| `sendSticker` | Send sticker |

#### Chat Actions

| Method | Description |
|--------|-------------|
| `sendChatAction` | Show typing indicator etc. |
| `setMessageReaction` | Set reaction on message |

#### Files

| Method | Description |
|--------|-------------|
| `getFile` | Get file download info |
| `getUserProfilePhotos` | Get user's profile photos |

#### Updating Messages

| Method | Description |
|--------|-------------|
| `editMessageText` | Edit text message |
| `editMessageCaption` | Edit message caption |
| `editMessageMedia` | Edit message media |
| `editMessageLiveLocation` | Edit live location |
| `stopMessageLiveLocation` | Stop live location updates |
| `editMessageReplyMarkup` | Edit inline keyboard |
| `stopPoll` | Stop poll |

#### Chat Management

| Method | Description |
|--------|-------------|
| `getChat` | Get chat info |
| `getChatAdministrators` | Get admin list |
| `getChatMemberCount` | Get member count |
| `getChatMember` | Get specific member info |
| `setChatPhoto` | Set chat photo |
| `deleteChatPhoto` | Delete chat photo |
| `setChatTitle` | Set chat title |
| `setChatDescription` | Set chat description |
| `pinChatMessage` | Pin message |
| `unpinChatMessage` | Unpin message |
| `unpinAllChatMessages` | Unpin all messages |
| `leaveChat` | Leave chat |
| `setChatPermissions` | Set default permissions |
| `getChatInviteLink` | Get invite link |
| `createChatInviteLink` | Create invite link |
| `editChatInviteLink` | Edit invite link |
| `revokeChatInviteLink` | Revoke invite link |
| `approveChatJoinRequest` | Approve join request |
| `declineChatJoinRequest` | Decline join request |
| `banChatMember` | Ban user |
| `unbanChatMember` | Unban user |
| `restrictChatMember` | Restrict user |
| `promoteChatMember` | Promote to admin |
| `setChatAdministratorCustomTitle` | Set admin title |
| `banChatSenderChat` | Ban channel/chat |
| `unbanChatSenderChat` | Unban channel/chat |
| `setChatStickerSet` | Set group sticker set |
| `deleteChatStickerSet` | Delete group sticker set |

#### Forum Topics

| Method | Description |
|--------|-------------|
| `getForumTopicIconStickers` | Get topic icon stickers |
| `createForumTopic` | Create forum topic |
| `editForumTopic` | Edit forum topic |
| `closeForumTopic` | Close topic |
| `reopenForumTopic` | Reopen topic |
| `deleteForumTopic` | Delete topic |
| `unpinAllForumTopicMessages` | Unpin all topic messages |
| `editGeneralForumTopic` | Edit general topic |
| `closeGeneralForumTopic` | Close general topic |
| `reopenGeneralForumTopic` | Reopen general topic |
| `hideGeneralForumTopic` | Hide general topic |
| `unhideGeneralForumTopic` | Unhide general topic |
| `unpinAllGeneralForumTopicMessages` | Unpin general topic messages |

#### Bot Commands

| Method | Description |
|--------|-------------|
| `setMyCommands` | Set bot commands |
| `deleteMyCommands` | Delete bot commands |
| `getMyCommands` | Get bot commands |
| `setMyName` | Set bot name |
| `getMyName` | Get bot name |
| `setMyDescription` | Set bot description |
| `getMyDescription` | Get bot description |
| `setMyShortDescription` | Set short description |
| `getMyShortDescription` | Get short description |
| `setChatMenuButton` | Set menu button |
| `getChatMenuButton` | Get menu button |
| `setMyDefaultAdministratorRights` | Set default admin rights |
| `getMyDefaultAdministratorRights` | Get default admin rights |

#### Stories

| Method | Description |
|--------|-------------|
| `postStory` | Post story (business) |
| `repostStory` | Repost story (business) |
| `editStory` | Edit story |
| `deleteStory` | Delete story |

#### Boosts

| Method | Description |
|--------|-------------|
| `getUserChatBoosts` | Get user's boosts for chat |

---

### Stickers

#### Types

| Type | Description |
|------|-------------|
| `Sticker` | Sticker object |
| `StickerSet` | Sticker set |
| `MaskPosition` | Mask positioning info |
| `InputSticker` | Sticker to add to set |

#### Methods

| Method | Description |
|--------|-------------|
| `sendSticker` | Send sticker |
| `getStickerSet` | Get sticker set |
| `getCustomEmojiStickers` | Get custom emoji info |
| `uploadStickerFile` | Upload sticker file |
| `createNewStickerSet` | Create new sticker set |
| `addStickerToSet` | Add sticker to set |
| `setStickerPositionInSet` | Change sticker position |
| `deleteStickerFromSet` | Remove sticker from set |
| `replaceStickerInSet` | Replace sticker in set |
| `setStickerEmojiList` | Set sticker emojis |
| `setStickerKeywords` | Set sticker keywords |
| `setStickerMaskPosition` | Set mask position |
| `setStickerSetTitle` | Set sticker set title |
| `setStickerSetThumbnail` | Set sticker set thumbnail |
| `setCustomEmojiStickerSetThumbnail` | Set custom emoji thumbnail |
| `deleteStickerSet` | Delete sticker set |

---

### Inline Mode

Bots can be called inline from any chat using `@botname query`.

#### Types

| Type | Description |
|------|-------------|
| `InlineQuery` | Incoming inline query |
| `InlineQueryResultsButton` | Button above results |

#### Result Types (20 types)

| Type | Description |
|------|-------------|
| `InlineQueryResultArticle` | Article/link result |
| `InlineQueryResultPhoto` | Photo result |
| `InlineQueryResultGif` | GIF result |
| `InlineQueryResultMpeg4Gif` | MP4 animation result |
| `InlineQueryResultVideo` | Video result |
| `InlineQueryResultAudio` | Audio result |
| `InlineQueryResultVoice` | Voice result |
| `InlineQueryResultDocument` | Document result |
| `InlineQueryResultLocation` | Location result |
| `InlineQueryResultVenue` | Venue result |
| `InlineQueryResultContact` | Contact result |
| `InlineQueryResultGame` | Game result |
| `InlineQueryResultCachedPhoto` | Cached photo result |
| `InlineQueryResultCachedGif` | Cached GIF result |
| `InlineQueryResultCachedMpeg4Gif` | Cached MP4 result |
| `InlineQueryResultCachedSticker` | Cached sticker result |
| `InlineQueryResultCachedDocument` | Cached document result |
| `InlineQueryResultCachedVideo` | Cached video result |
| `InlineQueryResultCachedVoice` | Cached voice result |
| `InlineQueryResultCachedAudio` | Cached audio result |

#### Input Message Content

| Type | Description |
|------|-------------|
| `InputTextMessageContent` | Text message content |
| `InputLocationMessageContent` | Location content |
| `InputVenueMessageContent` | Venue content |
| `InputContactMessageContent` | Contact content |
| `InputInvoiceMessageContent` | Invoice content |

#### Methods

| Method | Description |
|--------|-------------|
| `answerInlineQuery` | Answer inline query |
| `answerWebAppQuery` | Answer Web App query |

---

### Payments

Bots can accept payments via Telegram Stars or payment providers.

#### Types

| Type | Description |
|------|-------------|
| `LabeledPrice` | Price with label |
| `Invoice` | Invoice info |
| `ShippingAddress` | Shipping address |
| `OrderInfo` | Order information |
| `ShippingOption` | Shipping option |
| `SuccessfulPayment` | Successful payment |
| `RefundedPayment` | Refunded payment |
| `ShippingQuery` | Shipping query (update) |
| `PreCheckoutQuery` | Pre-checkout query (update) |
| `StarAmount` | Telegram Stars balance |
| `StarTransaction` | Star transaction |
| `StarTransactions` | List of transactions |

#### Methods

| Method | Description |
|--------|-------------|
| `sendInvoice` | Send invoice |
| `createInvoiceLink` | Create invoice link |
| `answerShippingQuery` | Answer shipping query |
| `answerPreCheckoutQuery` | Confirm pre-checkout |
| `getMyStarBalance` | Get Stars balance |
| `getStarTransactions` | Get Star transactions |
| `refundStarPayment` | Refund Stars payment |
| `editUserStarSubscription` | Edit subscription |

---

### Telegram Passport

Unified authorization for services requiring real-world ID.

#### Types

| Type | Description |
|------|-------------|
| `PassportData` | Shared passport data |
| `PassportFile` | Encrypted passport file |
| `EncryptedPassportElement` | Encrypted element |
| `EncryptedCredentials` | Decryption credentials |
| `PassportElementError*` | Various error types |

#### Methods

| Method | Description |
|--------|-------------|
| `setPassportDataErrors` | Report passport errors |

---

### Games

HTML5 games playable within Telegram.

#### Types

| Type | Description |
|------|-------------|
| `Game` | Game object |
| `GameHighScore` | High score entry |

#### Methods

| Method | Description |
|--------|-------------|
| `sendGame` | Send game |
| `setGameScore` | Set high score |
| `getGameHighScores` | Get high scores |

---

## TDLib (Telegram Database Library)

For building **full Telegram clients** (not just bots). Supports:
- All Telegram features
- Cross-platform (Android, iOS, Windows, macOS, Linux)
- Any programming language via FFI
- Automatic encryption, local storage, sync

> TDLib is a separate, more complex API. This library may optionally support it in Phase 5.

---

## Gateway API

For businesses to send verification codes via Telegram instead of SMS. Requires a business account with Telegram.

> Out of scope for initial library development.

---

## Summary Statistics

| Category | Count |
|----------|-------|
| **Update Types** | 23 |
| **Core Types** | ~100+ |
| **Methods** | ~90+ |
| **Inline Result Types** | 20 |
| **Payment Types** | ~12 |
| **Passport Types** | ~10 |
| **Game Types** | 2 |

---

## References

- [Bot API Documentation](https://core.telegram.org/bots/api)
- [TDLib Documentation](https://core.telegram.org/tdlib)
- [Telegram Passport](https://core.telegram.org/passport)
- [Payments](https://core.telegram.org/bots/payments)
- [Inline Bots](https://core.telegram.org/bots/inline)
- [Games Platform](https://core.telegram.org/bots/games)
- [Mini Apps / Web Apps](https://core.telegram.org/bots/webapps)
