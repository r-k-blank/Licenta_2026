import {
  ArrayMinSize,
  IsArray,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  Min,
} from 'class-validator';

export class CreateMessageDto {
  @IsNotEmpty()
  @IsString()
  receiverId: string;

  @IsOptional()
  @IsString()
  content?: string;

  @IsOptional()
  @IsString()
  type?: string; // text, image, location, voice

  @IsOptional()
  @IsString()
  imageUrl?: string;

  @IsOptional()
  @Min(-90)
  latitude?: number;

  @IsOptional()
  @Min(-180)
  longitude?: number;

  @IsOptional()
  @IsString()
  locationName?: string;

  @IsOptional()
  @IsString()
  audioUrl?: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  durationMs?: number;
}

export class SendMessageInConversationDto {
  @IsOptional()
  @IsString()
  content?: string;

  @IsOptional()
  @IsString()
  type?: string;

  @IsOptional()
  @IsString()
  imageUrl?: string;

  @IsOptional()
  @Min(-90)
  latitude?: number;

  @IsOptional()
  @Min(-180)
  longitude?: number;

  @IsOptional()
  @IsString()
  locationName?: string;

  @IsOptional()
  @IsString()
  audioUrl?: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  durationMs?: number;

  @IsOptional()
  @IsString()
  forwardedFromMessageId?: string;
}

export class UpdateMessageDto {
  @IsNotEmpty()
  @IsString()
  content: string;
}

export class ForwardMessageDto {
  @IsOptional()
  @IsString()
  receiverId?: string;

  @IsOptional()
  @IsString()
  targetConversationId?: string;
}

export class CreateGroupConversationDto {
  @IsNotEmpty()
  @IsString()
  name: string;

  @IsOptional()
  @IsString()
  avatar?: string;

  @IsArray()
  @ArrayMinSize(1)
  @IsString({ each: true })
  memberIds: string[];
}

export class AddConversationMembersDto {
  @IsArray()
  @ArrayMinSize(1)
  @IsString({ each: true })
  memberIds: string[];
}

export class MuteConversationDto {
  @IsOptional()
  @IsInt()
  @Min(1)
  durationHours?: number;
}
