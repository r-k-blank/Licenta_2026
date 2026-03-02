import { IsNotEmpty, IsOptional, IsString, IsNumber, IsBoolean, IsArray, ValidateNested } from 'class-validator';
import { Type } from 'class-transformer';

// DTO pentru un item din post (imagine + locație)
export class PostItemDto {
  @IsString()
  @IsNotEmpty()
  imageUrl!: string;

  @IsString()
  @IsOptional()
  locationName?: string;

  @IsString()
  @IsOptional()
  description?: string;

  @IsNumber()
  @IsOptional()
  latitude?: number;

  @IsNumber()
  @IsOptional()
  longitude?: number;

  @IsNumber()
  @IsOptional()
  orderIndex?: number;
}

export class CreatePostDto {
  @IsString()
  @IsNotEmpty()
  mainTitle!: string;

  @IsString()
  @IsOptional()
  type?: string; // 'single' sau 'journey'

  @IsString()
  @IsOptional()
  country?: string;

  @IsBoolean()
  @IsOptional()
  isPrivate?: boolean;

  @IsArray()
  @IsString({ each: true })
  @IsOptional()
  hashtags?: string[];

  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => PostItemDto)
  items!: PostItemDto[];
}
